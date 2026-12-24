import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:logging/logging.dart';

import '../domain/exercise.dart';
import '../domain/history.dart';
import '../domain/plan.dart';
import '../domain/session.dart';
import '../domain/set_drafts.dart';
import '../domain/stores.dart';
import '../models/workout_set.dart';
import '../services/live_workout_notification_service.dart';
import '../services/user_service.dart';
import '../services/workout_session_service.dart';
import 'rest_timer.dart';
import 'session_mapping.dart';

/// Sets, reps and cardio time of an exercise that joins a running workout.
const _newSets = 3;
const _newReps = 10;
const _newCardioSeconds = 600;

/// How late the end of a rest may be noticed and still be announced. A buzz
/// after the fact would confuse, a delayed notification still helps.
const _lateVibrationLimit = Duration(seconds: 3);
const _lateNotificationLimit = Duration(minutes: 2);

/// The running workout on top of [WorkoutSessionService], which stays the only
/// one that writes it. Rest and cardio clock are counted here.
///
/// Call [load] once at the start of the app.
// policy: allow-public-api the SessionStore of the real app.
class RunningSessionStore extends ChangeNotifier implements SessionStore {
  RunningSessionStore({
    WorkoutSessionService? service,
    this.now = DateTime.now,
    RestNotifications? notifications,
    Future<void> Function()? vibrate,
    bool Function()? isForeground,
    bool Function()? isVibrationOn,
    int Function()? defaultRestSeconds,
    bool Function()? isRestTimerOn,
    Listenable? settings,
    Listenable? exerciseEdits,
    Future<void> Function(double kg)? saveBodyWeight,
  }) : _service = service ?? WorkoutSessionService.instance,
       _notifications = notifications ?? LiveWorkoutNotificationService(),
       _vibrate = vibrate ?? HapticFeedback.vibrate,
       _isForeground = isForeground ?? _isAppInFront,
       _isVibrationOn =
           isVibrationOn ??
           (() => UserService.instance.currentProfile?.vibrate ?? true),
       _defaultRestSeconds =
           defaultRestSeconds ??
           (() => UserService.instance.currentProfile?.restSeconds ?? 120),
       _isRestTimerOn =
           isRestTimerOn ??
           (() => UserService.instance.currentProfile?.restTimer ?? true),
       _settings = settings ?? UserService.instance,
       _exerciseEdits = exerciseEdits,
       _saveBodyWeight = saveBodyWeight {
    _service.clock = now;
    _service.addListener(_onServiceChanged);
    _settings.addListener(_onSettingsChanged);
    _exerciseEdits?.addListener(_onExercisesChanged);
  }

  static bool _isAppInFront() {
    final state = SchedulerBinding.instance.lifecycleState;
    return state == null ||
        state == AppLifecycleState.resumed ||
        state == AppLifecycleState.inactive;
  }

  final Logger _logger = Logger('RunningSessionStore');
  final WorkoutSessionService _service;
  final Clock now;
  final RestNotifications _notifications;
  final Future<void> Function() _vibrate;
  final bool Function() _isForeground;
  final bool Function() _isVibrationOn;
  final int Function() _defaultRestSeconds;
  final bool Function() _isRestTimerOn;

  /// Tells of changes of the profile.
  final Listenable _settings;
  final Listenable? _exerciseEdits;

  /// Saves the body weight of a finished workout. Without it the service adds
  /// an entry.
  final Future<void> Function(double kg)? _saveBodyWeight;

  late final RestCountdown _countdown = RestCountdown(
    now: now,
    onChanged: notifyListeners,
    onEnded: _onRestEnded,
  );

  /// The workout that rest, cardio clock and last set time belong to.
  String? _workoutId;
  DateTime? _lastLoggedAt;

  /// By exercise id. At most one of them runs.
  final Map<String, CardioClock> _clocks = {};
  final SetDrafts _drafts = SetDrafts();
  final Map<String, List<SetEntry>> _last = {};
  final Map<String, List<double>> _plates = {};
  Future<PastWorkout>? _finishing;

  @override
  RunningWorkout? get current {
    final session = _service.currentSession;
    if (session == null || !_service.hasActiveSession) return null;
    return runningWorkoutOf(
      session,
      currentExerciseId: _currentExerciseId,
      lastLoggedAt: _lastLoggedAt,
      last: _last,
      defaultRestSeconds: _defaultRestSeconds(),
    );
  }

  String? get _currentExerciseId => _service.currentSession?.exercises
      .elementAtOrNull(_service.currentExerciseIndex)
      ?.id;

  @override
  RestTimer? get rest => _countdown.rest;

  @override
  CardioClock? get cardio => _clocks.values
      .map((clock) => cardioOf(clock.exerciseId))
      .nonNulls
      .where((clock) => clock.runningSince != null)
      .firstOrNull;

  /// A removed exercise has its clock again when the removal is undone.
  @override
  CardioClock? cardioOf(String exerciseId) {
    final exercises = _service.currentSession?.exercises ?? const [];
    return exercises.any((e) => e.id == exerciseId)
        ? _clocks[exerciseId]
        : null;
  }

  /// Restores the running workout with its rest and cardio clock.
  Future<void> load() async {
    if (!_service.hasActiveSession) await _service.reloadActiveSession();
    final session = _service.currentSession;
    if (session == null) {
      _syncAlert();
      await SessionMemory.erase();
      return;
    }
    _workoutId = session.id;
    final memory = await SessionMemory.read();
    if (memory != null && memory.workoutId == session.id) {
      _lastLoggedAt = memory.lastLoggedAt;
      _clocks.addAll({
        for (final clock in memory.clocks) clock.exerciseId: clock,
      });
      if (memory.rest case final rest? when _isRestTimerOn()) {
        _countdown.restore(rest);
      }
      if (memory.currentExerciseId case final id?) {
        await _service.selectExercise(id);
      }
    }
    // Replaces or removes what was scheduled before the app was closed.
    _syncAlert();
    await _readLast({for (final e in session.exercises) e.exerciseSlug});
    notifyListeners();
  }

  @override
  Future<void> start(WorkoutPlan plan) => _start({
    for (final e in plan.exercises) e.exercise.id,
  }, () => _service.startWorkout(templateOfPlan(plan), onlyIfIdle: true));

  @override
  Future<void> startEmpty() => _start(
    const {},
    () => _service.startFreeWorkout(name: 'Workout', onlyIfIdle: true),
  );

  @override
  Future<void> repeat(PastWorkout workout) async {
    final rests = await _service.restSecondsOf(workout.id);
    final template = templateOfPast(
      workout,
      restSecondsFor: (slug) => rests[slug] ?? _defaultRestSeconds(),
    );
    await _start({
      for (final e in workout.exercises) e.exercise.id,
    }, () => _service.startWorkout(template, onlyIfIdle: true));
  }

  /// "Last time" is read first, so that it is there from the first build.
  Future<void> _start(
    Set<String> slugs,
    Future<Object> Function() startSession,
  ) async {
    if (_service.hasActiveSession) {
      throw StateError('Another workout is running.');
    }
    await _readLast(slugs);
    await startSession();
    _forget();
    _workoutId = _service.currentSession?.id;
    await _remember();
    notifyListeners();
  }

  Future<void> _readLast(Set<String> slugs) async {
    try {
      final sets = await _service.lastLoggedSets(slugs);
      for (final slug in slugs) {
        _last[slug] = [...?sets[slug]?.map(loggedEntryOf)];
      }
    } catch (error, stackTrace) {
      // A workout can be logged without knowing the last one.
      _logger.severe('Failed to read the last sets', error, stackTrace);
    }
  }

  @override
  Future<void> selectExercise(String exerciseId) async {
    await _service.selectExercise(exerciseId);
    await _remember();
  }

  @override
  Future<void> logSet(String exerciseId, SetEntry entry) async {
    final exercise = _exercise(exerciseId);
    if (exercise == null) return;
    final isCardio = exercise.exercise.kind == ExerciseKind.cardio;
    final logged = await _service.logSet(
      exerciseId,
      setValuesOf(entry, isCardio: isCardio),
    );
    if (logged == null) return;

    _lastLoggedAt = now();
    _clocks.remove(exerciseId);
    if (isCardio || !logged.hasOpenSets || !_isRestTimerOn()) {
      _countdown.clear();
    } else {
      _countdown.start(_restAfter(logged.set));
    }
    // The first rest is when a notification is first needed. Asked before it is
    // scheduled, which iOS refuses without permission. Nothing waits for it.
    if (_countdown.rest != null) {
      _alert('ask for notifications', _notifications.askPermission);
    }
    _syncAlert();
    notifyListeners();
    await _remember();
  }

  int _restAfter(WorkoutSet set) =>
      set.targetRestSeconds ?? _defaultRestSeconds();

  SessionExercise? _exercise(String exerciseId) =>
      current?.exercises.where((e) => e.id == exerciseId).firstOrNull;

  @override
  Future<void> correctSet(
    String exerciseId,
    String setId,
    SetEntry entry,
  ) async {
    final exercise = _exercise(exerciseId);
    if (exercise == null) return;
    await _service.correctSet(
      exerciseId,
      setId,
      setValuesOf(
        entry,
        isCardio: exercise.exercise.kind == ExerciseKind.cardio,
      ),
    );
  }

  @override
  Future<void> addSet(String exerciseId) async {
    await _service.addSet(exerciseId, takeOverLoggedWeight: true);
    await _remember();
  }

  @override
  Future<void> addExercise(ExerciseInfo exercise) async {
    await _readLast({exercise.id});
    final isCardio = exercise.kind == ExerciseKind.cardio;
    final target = setTargetOf(
      isCardio
          ? const SetEntry.cardio(seconds: _newCardioSeconds, level: 0)
          : SetEntry.strength(reps: _newReps, kg: _bestLastKg(exercise.id)),
      isCardio: isCardio,
      restSeconds: _defaultRestSeconds(),
    );
    await _service.addPlannedExercise(
      exercise.id,
      List.filled(isCardio ? 1 : _newSets, target),
    );
    await _remember();
  }

  double _bestLastKg(String slug) => (_last[slug] ?? const <SetEntry>[]).fold(
    0,
    (best, set) => set.kg > best ? set.kg : best,
  );

  /// The new exercise takes over the number of open sets and their reps, with
  /// its own weight of last time.
  @override
  Future<void> swapExercise(String exerciseId, ExerciseInfo replacement) async {
    final old = _exercise(exerciseId);
    if (old == null) return;
    await _readLast({replacement.id});
    final isCardio = replacement.kind == ExerciseKind.cardio;
    final sameKind = old.exercise.kind == replacement.kind;
    final kg = _bestLastKg(replacement.id);

    SetTarget target(SetEntry entry) =>
        setTargetOf(entry, isCardio: isCardio, restSeconds: old.restSeconds);
    _plates.remove(exerciseId);
    _clocks.remove(exerciseId);
    _drafts.drop(old.sets);
    await _service.swapExercise(exerciseId, replacement.id, (replaced) {
      if (!sameKind) {
        return isCardio
            ? [
                target(
                  const SetEntry.cardio(seconds: _newCardioSeconds, level: 0),
                ),
              ]
            : List.filled(
                _newSets,
                target(SetEntry.strength(reps: _newReps, kg: kg)),
              );
      }
      return [
        for (final set in replaced)
          target(
            isCardio
                ? plannedEntryOf(set)
                : SetEntry.strength(reps: set.targetReps ?? _newReps, kg: kg),
          ),
      ];
    });
    await _remember();
  }

  @override
  Future<Undo> removeExercise(String exerciseId) async {
    _drafts.drop(_exercise(exerciseId)?.sets ?? const []);
    final removed = await _service.removeExercise(exerciseId);
    await _remember();
    return () async {
      if (removed == null) return;
      await _readLast({removed.exercise.exerciseSlug});
      await _service.restoreExercise(removed);
      await _remember();
    };
  }

  @override
  Future<void> moveExercise(String exerciseId, int to) async {
    await _service.moveExercise(exerciseId, to);
    await _remember();
  }

  @override
  List<double>? platesOf(String exerciseId) => _plates[exerciseId];

  @override
  void keepPlates(String exerciseId, List<double>? plates) {
    if (plates == null) {
      _plates.remove(exerciseId);
    } else {
      _plates[exerciseId] = List.unmodifiable(plates);
    }
    notifyListeners();
  }

  @override
  SetEntry? draftOf(SessionSet set) => _drafts.of(set);

  @override
  void keepDraft(SessionSet set, SetEntry? entry) => _drafts.keep(set, entry);

  @override
  void extendRest([int seconds = 30]) {
    if (_countdown.rest == null) return;
    _countdown.extend(Duration(seconds: seconds));
    _syncAlert();
    notifyListeners();
    unawaited(_remember());
  }

  @override
  void skipRest() {
    _countdown.clear();
    _syncAlert();
    notifyListeners();
    unawaited(_remember());
  }

  /// Starts the clock of an exercise, or lets it go on after a pause.
  @override
  Future<void> startCardio(String exerciseId) async {
    if (_exercise(exerciseId) == null) return;
    final old = _clocks[exerciseId];
    if (old?.runningSince != null) return;
    _pauseClocks();
    _clocks[exerciseId] = CardioClock(
      exerciseId: exerciseId,
      elapsed: old?.elapsed ?? Duration.zero,
      runningSince: now(),
    );
    notifyListeners();
    await _remember();
  }

  @override
  Future<void> pauseCardio() async {
    if (cardio == null) return;
    _pauseClocks();
    notifyListeners();
    await _remember();
  }

  void _pauseClocks() {
    final time = now();
    _clocks.updateAll((_, clock) => clock.pausedAt(time));
  }

  @override
  PastWorkout preview({int? minutes}) {
    final session = _service.currentSession;
    if (session == null || !_service.hasActiveSession) {
      throw StateError('No workout is running.');
    }
    return pastWorkoutOf(
      session,
      minutes: minutes ?? _minutesSince(session.startedAt!),
    );
  }

  /// Rounded up, and within what the finish screen allows.
  int _minutesSince(DateTime start) =>
      (now().difference(start).inSeconds / 60).ceil().clamp(1, 300);

  /// A second call while the first one runs gets the same result.
  @override
  Future<PastWorkout> finish(FinishDetails details) =>
      _finishing ??= _finish(details).whenComplete(() => _finishing = null);

  Future<PastWorkout> _finish(FinishDetails details) async {
    if (preview().exercises.isEmpty) {
      throw StateError('A workout without a logged set cannot be finished.');
    }
    final saveBodyWeight = _saveBodyWeight;
    final bodyWeight = details.bodyWeightKg;
    final completed = await _service.completeWorkout(
      notes: details.note.isEmpty ? null : details.note,
      mood: details.mood,
      durationOverride: Duration(minutes: details.minutes),
      postWorkoutWeight: saveBodyWeight == null ? bodyWeight : null,
      onlyCompletedSets: true,
    );
    if (saveBodyWeight != null && bodyWeight != null) {
      // The workout is saved, so finishing must not fail anymore.
      await _attempt('save the body weight', () => saveBodyWeight(bodyWeight));
    }
    return pastWorkoutOf(completed, minutes: details.minutes);
  }

  @override
  Future<void> discard() => _service.clearActiveSession(deleteFromDb: true);

  Future<void> _remember() async {
    final id = _service.currentSession?.id;
    if (id == null || id != _workoutId) return;
    await _attempt(
      'store the rest and clock',
      () => SessionMemory(
        workoutId: id,
        currentExerciseId: _currentExerciseId,
        lastLoggedAt: _lastLoggedAt,
        rest: _countdown.rest,
        clocks: _clocks.values.toList(),
      ).write(),
    );
  }

  /// Drops everything that belongs to one workout.
  void _forget() {
    _countdown.clear();
    _syncAlert();
    _clocks.clear();
    _drafts.clear();
    _lastLoggedAt = null;
    _workoutId = null;
    _plates.clear();
  }

  /// Switching the rest timer off ends a rest that runs.
  void _onSettingsChanged() {
    if (_isRestTimerOn() || _countdown.rest == null) return;
    skipRest();
  }

  void _onExercisesChanged() => unawaited(
    _attempt('read the exercises again', _service.refreshExerciseDetails),
  );

  /// The service also changes and ends workouts, not only this store.
  void _onServiceChanged() {
    final id = _service.hasActiveSession ? _service.currentSession!.id : null;
    if (_workoutId != null && _workoutId != id) {
      _forget();
      unawaited(_attempt('erase the rest and clock', SessionMemory.erase));
    }
    _workoutId ??= id;
    notifyListeners();
  }

  void _onRestEnded(Duration late) {
    if (_isForeground()) {
      // The app is there, so the scheduled notification must not show up.
      _alert('remove the rest notification', _notifications.cancelRestOver);
      if (_isVibrationOn() && late <= _lateVibrationLimit) {
        unawaited(_attempt('vibrate', _vibrate));
      }
    } else if (late <= _lateNotificationLimit) {
      _alert(
        'show that the rest is over',
        () => _notifications.showRestOver(vibrate: _isVibrationOn()),
      );
    }
  }

  /// Schedules the notification for the end of the running rest, or removes it
  /// if no rest is running.
  void _syncAlert() {
    final rest = _countdown.rest;
    if (rest != null && rest.endsAt.isAfter(now())) {
      _alert(
        'schedule the rest notification',
        () => _notifications.scheduleRestOver(
          rest.endsAt,
          vibrate: _isVibrationOn(),
        ),
      );
    } else {
      _alert('remove the rest notification', _notifications.cancelRestOver);
    }
  }

  Future<void>? _lastAlert;

  /// Changes to the notification run one after the other, so that a late
  /// schedule cannot undo a cancel.
  void _alert(String step, Future<void> Function() action) {
    Future<void> run() => _attempt(step, action);
    final previous = _lastAlert;
    final result = previous == null ? run() : previous.then((_) => run());
    _lastAlert = result;
    unawaited(
      result.whenComplete(() {
        if (identical(_lastAlert, result)) _lastAlert = null;
      }),
    );
  }

  Future<void> _attempt(String step, Future<void> Function() action) async {
    try {
      await action();
    } catch (error, stackTrace) {
      _logger.warning('Failed to $step', error, stackTrace);
    }
  }

  @override
  void dispose() {
    _service.removeListener(_onServiceChanged);
    _settings.removeListener(_onSettingsChanged);
    _exerciseEdits?.removeListener(_onExercisesChanged);
    _countdown.clear();
    super.dispose();
  }
}
