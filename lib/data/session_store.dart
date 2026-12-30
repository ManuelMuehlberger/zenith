import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:logging/logging.dart';

import '../domain/cover.dart';
import '../domain/cover_spec.dart';
import '../domain/dumbbells.dart';
import '../domain/exercise.dart';
import '../domain/history.dart';
import '../domain/lighter.dart';
import '../domain/live_card.dart';
import '../domain/plan.dart';
import '../domain/plan_trace.dart';
import '../domain/profile.dart';
import '../domain/session.dart';
import '../domain/set_drafts.dart';
import '../domain/still_on.dart';
import '../domain/stores.dart';
import '../domain/time_away.dart';
import '../domain/usual_sets.dart';
import '../models/workout_set.dart';
import '../services/exercise_switch_service.dart';
import '../services/live_activity_service.dart';
import '../services/user_service.dart';
import '../services/workout_session_service.dart';
import 'live_sync.dart';
import 'rest_timer.dart';
import 'serial_queue.dart';
import 'session_mapping.dart';

/// Sets, reps and cardio time of an exercise that joins a running workout.
const _newSets = 3;
const _newReps = 10;
const _newCardioSeconds = 600;

/// How late the end of a rest may be noticed and still be felt and heard. A
/// buzz after the fact would confuse.
const _lateRestLimit = Duration(seconds: 3);

/// The running workout on top of [WorkoutSessionService], which stays the only
/// one that writes it. Rest and cardio clock are counted here, and the live card
/// outside the app follows it.
///
/// Call [load] once at the start of the app.
// policy: allow-public-api the SessionStore of the real app.
class RunningSessionStore extends ChangeNotifier implements SessionStore {
  RunningSessionStore({
    WorkoutSessionService? service,
    this.now = DateTime.now,
    LiveActivity? live,
    DrawCover? drawCover,
    bool Function()? isForeground,
    bool Function()? isVibrationOn,
    bool Function()? isRestSoundOn,
    int Function()? defaultRestSeconds,
    bool Function()? isRestTimerOn,
    WeightUnit Function()? unit,
    Dumbbells? Function()? dumbbells,
    ValueNotifier<LiveTarget?>? liveTarget,
    Listenable? settings,
    Listenable? exerciseEdits,
    Future<void> Function(double kg)? saveBodyWeight,
    WorkoutPlan? Function(String id)? planOf,
    UsualSets Function(ExerciseInfo exercise)? usual,
    DateTime? Function()? lastWorkout,
  }) : _planOf = planOf,
       _lastWorkout = lastWorkout,
       _usual = usual,
       _dumbbells = dumbbells ?? (() => null),
       _service = service ?? WorkoutSessionService.instance,
       _live = live ?? LiveActivityService.instance,
       _drawCover = drawCover,
       _isForeground = isForeground ?? _isAppInFront,
       _isVibrationOn =
           isVibrationOn ??
           (() => UserService.instance.currentProfile?.vibrate ?? true),
       _isRestSoundOn =
           isRestSoundOn ??
           (() => UserService.instance.currentProfile?.restSound ?? false),
       _defaultRestSeconds =
           defaultRestSeconds ??
           (() => UserService.instance.currentProfile?.restSeconds ?? 120),
       _isRestTimerOn =
           isRestTimerOn ??
           (() => UserService.instance.currentProfile?.restTimer ?? true),
       _unit =
           unit ??
           (() => UserService.instance.units.name == 'imperial'
               ? WeightUnit.lb
               : WeightUnit.kg),
       _settings = settings ?? UserService.instance,
       _exerciseEdits = exerciseEdits,
       _saveBodyWeight = saveBodyWeight {
    _service.clock = now;
    _service.addListener(_onServiceChanged);
    _settings.addListener(_onSettingsChanged);
    _exerciseEdits?.addListener(_onExercisesChanged);
    _live.listen(
      onTapped: _catchUpSoon,
      onOpened: (name) =>
          liveTarget?.value = LiveTarget.values.asNameMap()[name],
    );
  }

  static bool _isAppInFront() {
    final state = SchedulerBinding.instance.lifecycleState;
    // A tap on the live card starts the app on an iPhone without a window, and
    // that is inactive, too.
    return state == null ||
        state == AppLifecycleState.resumed ||
        state == AppLifecycleState.inactive &&
            PlatformDispatcher.instance.views.any(
              (view) => !view.physicalSize.isEmpty,
            );
  }

  final Logger _logger = Logger('RunningSessionStore');
  final WorkoutSessionService _service;
  final _switches = ExerciseSwitchService.instance;
  final Clock now;
  final LiveActivity _live;
  final DrawCover? _drawCover;
  final bool Function() _isForeground;
  final bool Function() _isVibrationOn;
  final bool Function() _isRestSoundOn;
  final int Function() _defaultRestSeconds;
  final bool Function() _isRestTimerOn;
  final WeightUnit Function() _unit;

  /// How an added exercise is usually done.
  final UsualSets Function(ExerciseInfo exercise)? _usual;

  /// When the last finished workout started, of whatever plan.
  final DateTime? Function()? _lastWorkout;

  /// Set for the first workout after a break.
  Lighter? _lighter;

  /// The sizes of the gym, by which a weight climbs.
  final Dumbbells? Function() _dumbbells;

  /// Tells of changes of the profile.
  final Listenable _settings;
  final Listenable? _exerciseEdits;

  /// Saves the body weight of a finished workout. Without it the service adds
  /// an entry.
  final Future<void> Function(double kg)? _saveBodyWeight;

  /// The stored plan a repeated workout belongs to.
  final WorkoutPlan? Function(String id)? _planOf;

  late final RestCountdown _countdown = RestCountdown(
    now: now,
    onChanged: notifyListeners,
    onEnded: _onRestEnded,
  );

  late final LiveSync _sync = LiveSync(
    live: _live,
    read: _liveCard,
    apply: _applyTap,
    drawCover: _drawCover,
  );

  /// The workout that rest, cardio clock and last set time belong to.
  String? _workoutId;
  DateTime? _lastLoggedAt;
  DateTime? _keptAt;
  DateTime? _askedFor;

  /// Unlike [rest] this stays after the end, for the live card: until the next
  /// set is logged, the rest is skipped or a cardio clock starts.
  RestTimer? _lastRest;

  /// The set that [_lastRest] follows.
  String? _restSetId;
  PlanTrace? _trace;

  /// The number of the last tap on the live card that is stored.
  var _appliedTap = 0;

  /// A tap started a rest, but only an app in front can ask whether its end may
  /// be announced.
  var _hasToAsk = false;

  /// Before [load] nobody knows whether a workout runs.
  var _loaded = false;

  /// Changes under way that are only complete together.
  var _open = 0;

  /// By exercise id. At most one of them runs.
  final Map<String, CardioClock> _clocks = {};
  final SetDrafts _drafts = SetDrafts();
  final _aheads = SerialQueue();
  final Map<String, List<SetEntry>> _last = {};
  final Map<String, List<double>> _plates = {};
  Future<PastWorkout>? _finishing;

  @override
  RunningWorkout? get current => _workout(_currentExerciseId);

  RunningWorkout? _workout(String? currentExerciseId) {
    final session = _service.currentSession;
    if (session == null || !_service.hasActiveSession) return null;
    // Less is only shown and logged: what is stored for a set stays, so that
    // "As before" is exactly that.
    return lighterWorkout(
      runningWorkoutOf(
        session,
        currentExerciseId: currentExerciseId,
        lastLoggedAt: _lastLoggedAt,
        last: _last,
        defaultRestSeconds: _defaultRestSeconds(),
      ),
      percent: _lighter?.percent ?? 0,
      unit: _unit(),
      dumbbells: _dumbbells(),
    );
  }

  @override
  Lighter? get lighter {
    final workout = current;
    return workout != null && offersLighter(workout) ? _lighter : null;
  }

  @override
  Future<void> chooseLighter(int percent) async {
    final offer = lighter;
    if (offer == null || !lighterChoices.contains(percent)) return;
    List<SessionSet> sets() => [
      for (final exercise in current!.exercises) ...exercise.sets,
    ];
    // A change that was not stored yet holds only for the set as it was, so it
    // moves on to the set as it is now.
    final before = {
      for (final set in sets())
        if (_drafts.of(set) case final draft?)
          set.id: (draft: draft, kg: set.planned.kg),
    };
    _lighter = (days: offer.days, percent: percent);
    // What was tapped onto a bar no longer says the weight.
    _plates.clear();
    for (final set in sets()) {
      final kept = before[set.id];
      if (kept == null) continue;
      final (:draft, :kg) = kept;
      _drafts.keep(
        set,
        draft.kg == kg ? draft.copyWith(kg: set.planned.kg) : draft,
      );
    }
    notifyListeners();
    await _remember();
  }

  String? get _currentExerciseId => _service.currentSession?.exercises
      .elementAtOrNull(_service.currentExerciseIndex)
      ?.id;

  @override
  PlanTrace? get trace => current == null ? null : _trace;

  @override
  QuietTime? get quiet {
    final workout = current;
    if (workout == null) return null;
    final since = quietSince(
      startedAt: workout.startedAt,
      lastLoggedAt: _lastLoggedAt,
      clockSince: cardio?.runningSince,
      keptAt: _keptAt,
    );
    return (since: since, asked: since == _askedFor);
  }

  @override
  Future<void> keepGoing() async {
    _keptAt = now();
    notifyListeners();
    await _remember();
  }

  @override
  Future<void> markAsked(DateTime since) async {
    _askedFor = since;
    await _remember();
  }

  @override
  RestTimer? get rest => _countdown.rest;

  @override
  String? get restSetId => _restSetId;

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

  @override
  void notifyListeners() {
    super.notifyListeners();
    _refreshLive();
  }

  void _refreshLive() {
    if (_loaded && _open == 0) _sync.refresh();
  }

  /// The live card changes once, after all of [change].
  Future<T> _together<T>(Future<T> Function() change) async {
    _open++;
    try {
      return await change();
    } finally {
      _open--;
      _refreshLive();
    }
  }

  ({LiveCard card, CoverSpec cover, bool vibrate, bool sound, int applied})?
  _liveCard() {
    var workout = current;
    if (workout == null) return null;
    // Until the next set or "Skip" the card is about the break, also after
    // its end, and not about an exercise that is looked at.
    workout = _workout(
      exerciseUp(workout, resting: _lastRest != null, restSetId: _restSetId),
    )!;
    return (
      card: liveCardOf(
        workout,
        unit: _unit(),
        restTimer: _isRestTimerOn(),
        clockOf: cardioOf,
        draftOf: draftOf,
        rest: _lastRest,
        keptAt: _keptAt,
      ),
      cover: workout.cover,
      vibrate: _isVibrationOn(),
      sound: _isRestSoundOn(),
      applied: _appliedTap,
    );
  }

  @override
  Future<void> catchUp() async {
    if (!_loaded) return;
    try {
      await _together(_sync.catchUp);
    } finally {
      // The system may have taken the card away while the app was gone.
      _sync.refreshAlways();
      if (_hasToAsk && _isForeground()) _askForNotifications();
    }
  }

  /// When nothing depends on it. What could not be stored is tried again later.
  void _catchUpSoon() => unawaited(_attempt('take over the taps', catchUp));

  /// Applies a tap on the live card with the time of the tap. Throws if it
  /// cannot be stored: the phone then keeps it.
  Future<void> _applyTap(LiveTap tap) async {
    final id = _service.currentSession?.id;
    if (id == null || tap.workoutId != id || tap.number <= _appliedTap) return;
    final exercise = _exercise(tap.exerciseId);
    final last = _lastLoggedAt;
    // Else the app went on since, and its rest counts.
    final isNewest =
        last == null ||
        !tap.at.isBefore(last) ||
        _liveCard()?.card.steps.first.setId == tap.setId;
    if (tap.isLog) {
      final set = exercise?.sets.where((s) => s.id == tap.setId).firstOrNull;
      // One that was removed starts no break.
      if (set == null) {
        _logger.warning('The set ${tap.setId} of a tap is gone');
      } else {
        await _logTapped(exercise!, set, tap);
        if (isNewest) {
          _lastLoggedAt = tap.at;
          _restSetId = tap.setId;
          _restore(tap.rest);
        }
      }
    } else {
      if (isNewest) _restore(tap.rest);
      if (exercise != null) _turnClock(tap);
    }
    // One write, so that the number always fits what is stored with it.
    await _memory(id, appliedTap: tap.number).write();
    _appliedTap = tap.number;
    if (tap.rest != null) _hasToAsk = true;
    notifyListeners();
  }

  /// Only these two taps change a clock: others can come while the clock of
  /// another exercise runs.
  void _turnClock(LiveTap tap) {
    final clock = tap.clock;
    if (clock == null) return;
    if (tap.action == LiveAction.start) {
      if (_clocks[tap.exerciseId]?.runningSince != null) return;
      _pauseClocks(tap.at);
      _clocks[tap.exerciseId] = clock;
    } else if (tap.action == LiveAction.pause) {
      _clocks[tap.exerciseId] = clock;
    }
  }

  /// Does nothing if [set] is logged already: the app may have ended before it
  /// could remember the tap.
  Future<void> _logTapped(
    SessionExercise exercise,
    SessionSet set,
    LiveTap tap,
  ) async {
    if (set.logged == null) {
      // Only a normal set passes its weight on to the others.
      _drafts.drop(set.kind.isMeasured ? exercise.sets : [set]);
      final isCardio = exercise.exercise.kind == ExerciseKind.cardio;
      await _service.logSet(
        exercise.id,
        setValuesOf(tap.entry, isCardio: isCardio),
        setId: set.id,
      );
    }
    _clocks.remove(exercise.id);
  }

  /// Takes up a rest that was started outside. One that is over is not
  /// announced again.
  void _restore(RestTimer? rest) {
    final kept = _isRestTimerOn() ? rest : null;
    _lastRest = kept;
    if (kept == null) {
      _countdown.clear();
    } else {
      _countdown.restore(kept);
    }
  }

  /// Restores the running workout with its rest and cardio clock, and takes
  /// over what was tapped on the live card since.
  Future<void> load() async {
    if (!_service.hasActiveSession) await _service.reloadActiveSession();
    final session = _service.currentSession;
    if (session == null) {
      await SessionMemory.erase();
      _loaded = true;
      _sync.refreshAlways();
      return;
    }
    _workoutId = session.id;
    final memory = await SessionMemory.read();
    if (memory != null && memory.workoutId == session.id) {
      _lastLoggedAt = memory.lastLoggedAt;
      _clocks.addAll({
        for (final clock in memory.clocks) clock.exerciseId: clock,
      });
      _appliedTap = memory.appliedTap;
      _keptAt = memory.keptAt;
      _askedFor = memory.askedFor;
      _trace = memory.trace;
      _restSetId = memory.restSetId;
      _lighter = memory.lighter;
      _restore(memory.rest);
      if (memory.currentExerciseId case final id?) {
        await _service.selectExercise(id);
      }
      // Before the taps, which log some of these sets.
      await _attempt('take up the changed values', () async {
        _drafts.restore(memory.drafts, [
          for (final exercise in current!.exercises) ...exercise.sets,
        ]);
      });
    }
    // Without them the app must start all the same. They stay with the phone.
    await _attempt('take over the taps', _sync.catchUp);
    _loaded = true;
    await _readLast({
      for (final e in session.exercises) e.exerciseSlug,
    }, planId: session.templateId);
    notifyListeners();
    // For a tap that came in the meantime.
    _catchUpSoon();
  }

  @override
  Future<void> start(WorkoutPlan plan) => _start(
    {for (final e in plan.exercises) e.exercise.id},
    () => _service.startWorkout(
      templateOfPlan(plan, prefill: _prefill),
      onlyIfIdle: true,
    ),
    from: plan,
    planId: plan.id,
  );

  List<SetPrefill?> _prefill(PlannedExercise planned) => _prefillsOf(
    planned.sets,
    planned.exercise,
    way: planned.way,
    topReps: planned.range,
  );

  List<SetPrefill?> _prefillsOf(
    List<SetEntry> planned,
    ExerciseInfo exercise, {
    required WeightWay way,
    required int? topReps,
  }) => prefillsOf(
    planned,
    exercise: exercise,
    way: way,
    topReps: topReps,
    last: _last[exercise.id] ?? const [],
    unit: _unit(),
    dumbbells: _dumbbells(),
  );

  /// Gives an exercise that joined the workout what it starts with.
  Future<void> _fill(
    SessionExercise? added, {
    WeightWay way = WeightWay.last,
    int? topReps,
  }) async {
    if (added == null || added.exercise.kind == ExerciseKind.cardio) return;
    await _service.prefill(
      added.id,
      way: way,
      topReps: topReps,
      starts: _prefillsOf(
        [for (final set in added.sets) set.planned],
        added.exercise,
        way: way,
        topReps: topReps,
      ),
    );
  }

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
    await _start(
      {for (final e in workout.exercises) e.exercise.id},
      () => _service.startWorkout(template, onlyIfIdle: true),
      from: _planOf?.call(template.id),
      planId: template.id,
    );
  }

  /// "Last time" is read first, so that it is there from the first build.
  Future<void> _start(
    Set<String> slugs,
    Future<Object> Function() startSession, {
    WorkoutPlan? from,
    String? planId,
  }) => _together(() async {
    if (_service.hasActiveSession) {
      throw StateError('Another workout is running.');
    }
    await _readLast(slugs, planId: planId);
    await startSession();
    _forget();
    _lighter = _offerAfterBreak();
    _workoutId = _service.currentSession?.id;
    if (from != null) _trace = PlanTrace.of(from, current!.exercises);
    await _remember();
    notifyListeners();
  });

  Lighter? _offerAfterBreak() {
    try {
      final days = daysAway(_lastWorkout?.call(), now());
      return days == null ? null : (days: days, percent: usualLighter);
    } catch (error, stackTrace) {
      // A workout can be started without the offer.
      _logger.severe('Failed to read the last workout', error, stackTrace);
      return null;
    }
  }

  Future<void> _readLast(Set<String> slugs, {String? planId}) async {
    try {
      final sets = await _service.lastLoggedSets(slugs, templateId: planId);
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
  Future<void> logSet(String exerciseId, SetEntry entry) => _together(() async {
    final exercise = _exercise(exerciseId);
    // The set that is open now. A tap on the live card may be faster.
    final open = exercise?.sets.where((set) => set.logged == null).firstOrNull;
    if (exercise == null || open == null) return;
    final isCardio = exercise.exercise.kind == ExerciseKind.cardio;
    final logged = await _service.logSet(
      exerciseId,
      setValuesOf(entry, isCardio: isCardio),
      setId: open.id,
    );
    if (logged == null) return;

    _lastLoggedAt = now();
    _restSetId = open.id;
    _clocks.remove(exerciseId);
    if (isCardio || !logged.hasOpenSets || !_isRestTimerOn()) {
      _countdown.clear();
    } else {
      _countdown.start(_restAfter(logged.set));
    }
    _lastRest = _countdown.rest;
    // The first set is when notifications are first needed.
    _askForNotifications();
    notifyListeners();
    await _remember();
  });

  /// Nothing waits for the answer.
  void _askForNotifications() {
    _hasToAsk = false;
    unawaited(
      _attempt(
        'ask for notifications',
        () => _live.askPermission(resting: _lastRest != null),
      ),
    );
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
  Future<void> addSet(
    String exerciseId, {
    SetKind kind = SetKind.normal,
  }) async {
    await _service.addSet(
      exerciseId,
      takeOverLoggedWeight: true,
      kind: kind,
      start: kind == SetKind.normal ? null : _lastOf(exerciseId, kind),
      keepLifted: _lighter != null,
    );
    await _remember();
  }

  /// What the new warm-up or wind-down did last time.
  ({int reps, double weight})? _lastOf(String exerciseId, SetKind kind) {
    final exercise = _exercise(exerciseId);
    if (exercise == null) return null;
    final kinds = exercise.kinds;
    final place = placeOfAddedSet(
      kinds,
      kind,
      open: [for (final set in exercise.sets) set.logged == null],
    );
    final last = sameSetOf(
      _last[exercise.exercise.id] ?? const [],
      [...kinds]..insert(place, kind),
      place,
    );
    return last == null ? null : (reps: last.reps, weight: last.kg);
  }

  @override
  Future<Undo> removeSet(String exerciseId, {String? setId}) =>
      _together(() async {
        final exercise = _exercise(exerciseId);
        final set = exercise == null
            ? null
            : setId == null
            ? removableSet(exercise)
            : exercise.sets.where((set) => set.id == setId).firstOrNull;
        final draft = set == null ? null : _drafts.of(set);
        final removed = set == null
            ? null
            : await _service.removeSet(exerciseId, setId: set.id);
        if (removed == null) return () async {};
        _drafts.drop([set!]);
        final putBack = _afterRemoval(exercise!, set);
        notifyListeners();
        await _remember();
        return () => _together(() async {
          if (_service.currentSession?.id != removed.sessionId) return;
          await _service.restoreSet(removed);
          final restored = _exercise(
            exerciseId,
          )?.sets.where((s) => s.id == set.id).firstOrNull;
          if (restored == null) return;
          _drafts.keep(restored, draft);
          putBack();
          notifyListeners();
          await _remember();
        });
      });

  /// Ends what went with the removed [set] of [before]: the clock of its cardio
  /// set, the break after it or after the last open set, and the time of the
  /// last set when none is logged anymore. Returns what puts that back, as far
  /// as nothing else happened since.
  VoidCallback _afterRemoval(SessionExercise before, SessionSet set) {
    final exercises = current!.exercises;
    final sets = exercises.expand((e) => e.sets);
    final isUp = before.sets.where((s) => s.logged == null).firstOrNull == set;
    final clock = isUp ? _clocks.remove(before.id) : null;
    final ends = set.id == _restSetId || sets.every((s) => s.logged != null);
    final rest = ends ? _lastRest : null;
    if (ends) {
      _countdown.clear();
      _lastRest = null;
    }
    final lastLoggedAt = _lastLoggedAt;
    final isNoneLogged = sets.every((s) => s.logged == null);
    if (isNoneLogged) _lastLoggedAt = null;
    final after = _lastLoggedAt;

    return () {
      if (clock != null && !_clocks.containsKey(before.id)) {
        _clocks[before.id] = cardio == null ? clock : clock.pausedAt(now());
      }
      if (_lastLoggedAt != after) return;
      _lastLoggedAt = lastLoggedAt;
      if (rest != null && _lastRest == null && cardio == null) _restore(rest);
    };
  }

  /// A turning wheel changes a set faster than it is written, so each change
  /// is compared with the one before.
  @override
  Future<void> changeSet(String exerciseId, String setId, SetEntry entry) =>
      _aheads.run(() => _changeSet(exerciseId, setId, entry));

  Future<void> _changeSet(
    String exerciseId,
    String setId,
    SetEntry entry,
  ) async {
    final exercise = _exercise(exerciseId);
    final set = exercise?.sets.where((set) => set.id == setId).firstOrNull;
    if (set == null || set.logged != null) return;
    if (exercise!.exercise.kind == ExerciseKind.cardio) return;
    _drafts.drop([set]);
    final shown = strengthStart(exercise.exercise, set, _unit());
    // Only an entered weight stops the set from taking over a logged one.
    final weight = entry.kg == shown.kg ? null : entry.kg;
    final reps = entry.reps == shown.reps ? null : entry.reps;
    if (weight == null && reps == null) return notifyListeners();
    await _service.changeSet(exerciseId, setId, weight: weight, reps: reps);
  }

  @override
  Future<void> setKind(String exerciseId, String setId, SetKind kind) async {
    await _service.setKind(exerciseId, setId, kind);
  }

  @override
  Future<void> addExercise(ExerciseInfo exercise) async {
    await _readLast({exercise.id}, planId: _planId);
    final isCardio = exercise.kind == ExerciseKind.cardio;
    final usual =
        _usual?.call(exercise) ??
        (sets: plainSets(exercise), restSeconds: _defaultRestSeconds());
    final kg = _bestLastKg(exercise.id);
    await _service.addPlannedExercise(exercise.id, [
      for (final set in usual.sets)
        setTargetOf(
          // A warm-up or wind-down starts with its own of last time.
          isCardio ? set : set.copyWith(kg: set.kind.isMeasured ? kg : 0),
          isCardio: isCardio,
          restSeconds: usual.restSeconds,
        ),
    ]);
    await _fill(current?.exercises.lastOrNull);
    await _remember();
  }

  String? get _planId => _service.currentSession?.templateId;

  double _bestLastKg(String slug) => measuredSets(
    _last[slug] ?? const [],
  ).fold(0, (best, set) => set.kg > best ? set.kg : best);

  /// The new exercise takes over the number of open sets and their reps, with
  /// its own weight of last time.
  @override
  Future<void> swapExercise(String exerciseId, ExerciseInfo replacement) async {
    final old = _exercise(exerciseId);
    final workoutId = _service.currentSession?.id;
    if (old == null || workoutId == null) return;
    await _readLast({replacement.id}, planId: _planId);
    final stored = _service.currentSession!.exercises.firstWhere(
      (e) => e.id == exerciseId,
    );
    final isCardio = replacement.kind == ExerciseKind.cardio;
    final sameKind = old.exercise.kind == replacement.kind;
    final kg = _bestLastKg(replacement.id);

    SetTarget target(SetEntry entry) =>
        setTargetOf(entry, isCardio: isCardio, restSeconds: old.restSeconds);
    _plates.remove(exerciseId);
    _clocks.remove(exerciseId);
    _drafts.drop(old.sets);
    final before = {for (final e in current!.exercises) e.id};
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
                // A warm-up or wind-down takes no weight: it starts with its
                // own of last time.
                : SetEntry.strength(
                    reps: set.changedReps ?? set.targetReps ?? _newReps,
                    kg: set.kind.isMeasured ? kg : 0,
                    kind: set.kind,
                  ),
          ),
      ];
    });
    // A switched exercise keeps the way, with its own weight.
    await _fill(
      current?.exercises.where((e) => !before.contains(e.id)).firstOrNull,
      way: sameKind ? stored.weightWay : WeightWay.last,
      topReps: sameKind ? stored.topReps : null,
    );
    _noteOrigin(old, before);
    await _attempt(
      'note the switch',
      () => _switches.record(
        workoutId: workoutId,
        from: old.exercise.id,
        to: replacement.id,
        at: now(),
        hasSets: old.sets.any((set) => set.logged != null),
      ),
    );
    await _remember();
  }

  /// The exercise that was not there [before] the switch takes the place of
  /// [old].
  void _noteOrigin(SessionExercise old, Set<String> before) {
    final added = current?.exercises.where((e) => !before.contains(e.id));
    if (added == null || added.isEmpty) return;
    _trace = _trace?.switched(
      old.id,
      added.first.id,
      oldStays: old.sets.any((set) => set.logged != null),
    );
  }

  @override
  Future<Undo> removeExercise(String exerciseId) async {
    _drafts.drop(_exercise(exerciseId)?.sets ?? const []);
    final removed = await _service.removeExercise(exerciseId);
    await _remember();
    return () async {
      if (removed == null) return;
      await _readLast({removed.exercise.exerciseSlug}, planId: _planId);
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
  void keepDraft(SessionSet set, SetEntry? entry) {
    final had = _drafts.of(set) != null;
    _drafts.keep(set, entry);
    if (!_loaded) return;
    _sync.refreshSoon();
    // The app may be closed before anything else is stored.
    if (had || entry != null) unawaited(_remember());
  }

  @override
  void extendRest([int seconds = 30]) {
    if (_countdown.rest == null) return;
    _countdown.extend(Duration(seconds: seconds));
    _lastRest = _countdown.rest;
    notifyListeners();
    unawaited(_remember());
  }

  @override
  void skipRest() {
    _countdown.clear();
    _lastRest = null;
    notifyListeners();
    unawaited(_remember());
  }

  /// Starts the clock of an exercise, or lets it go on after a pause.
  @override
  Future<void> startCardio(String exerciseId) async {
    if (_exercise(exerciseId) == null) return;
    final old = _clocks[exerciseId];
    if (old?.runningSince != null) return;
    _countdown.clear();
    _lastRest = null;
    _pauseClocks(now());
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
    _pauseClocks(now());
    notifyListeners();
    await _remember();
  }

  void _pauseClocks(DateTime time) =>
      _clocks.updateAll((_, clock) => clock.pausedAt(time));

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
    // Throws if a tap cannot be stored: without the workout it would be lost.
    await catchUp();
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
  Future<void> discard() async {
    await catchUp();
    final id = _service.currentSession?.id;
    await _service.clearActiveSession(deleteFromDb: true);
    // What was switched in it did not happen.
    if (id != null) {
      await _attempt('forget the switches', () => _switches.forget(id));
    }
  }

  Future<void> _remember() async {
    final id = _service.currentSession?.id;
    if (id == null || id != _workoutId) return;
    await _attempt('store the rest and clock', _memory(id).write);
  }

  SessionMemory _memory(String workoutId, {int? appliedTap}) => SessionMemory(
    workoutId: workoutId,
    currentExerciseId: _currentExerciseId,
    lastLoggedAt: _lastLoggedAt,
    rest: _lastRest,
    restSetId: _restSetId,
    clocks: _clocks.values.toList(),
    appliedTap: appliedTap ?? _appliedTap,
    keptAt: _keptAt,
    askedFor: _askedFor,
    trace: _trace,
    drafts: _drafts.toJson(),
    lighter: _lighter,
  );

  /// Drops everything that belongs to one workout.
  void _forget() {
    _countdown.clear();
    _lastRest = null;
    _restSetId = null;
    _appliedTap = 0;
    _clocks.clear();
    _drafts.clear();
    _lastLoggedAt = null;
    _keptAt = null;
    _askedFor = null;
    _trace = null;
    _lighter = null;
    _workoutId = null;
    _plates.clear();
  }

  /// Switching the rest timer off ends a rest that runs. The unit, the
  /// vibration and the sound are on the live card.
  void _onSettingsChanged() {
    if (_isRestTimerOn() || _lastRest == null) return _refreshLive();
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

  /// With the app in the back the phone announces it, see [LiveActivity].
  void _onRestEnded(Duration late) {
    _sync.refreshAlways();
    if (!_isForeground() || late > _lateRestLimit) return;
    if (_isVibrationOn()) unawaited(_attempt('vibrate', _live.vibrate));
    if (_isRestSoundOn()) {
      unawaited(_attempt('play the sound', _live.playRestEnd));
    }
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
    _sync.dispose();
    super.dispose();
  }
}
