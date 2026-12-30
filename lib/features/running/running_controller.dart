import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:logging/logging.dart';

import '../../domain/dumbbells.dart';
import '../../domain/exercise.dart';
import '../../domain/insights.dart';
import '../../domain/lighter.dart';
import '../../domain/plan.dart';
import '../../domain/profile.dart';
import '../../domain/session.dart';
import '../../domain/stores.dart';
import '../../theme/zenith_tokens.dart';

/// What the running workout page holds itself: the set that is being corrected
/// and whether the buttons of the card are locked. Everything else is read from
/// the store, also the values that are entered and not logged yet.
///
/// Notifies when another set is being corrected. [drafts] notifies when a value
/// changes, so that a turning wheel rebuilds only what shows its number.
class RunningController extends ChangeNotifier {
  RunningController({required this.stores, required this.onError}) {
    stores.insights.addListener(_bests.clear);
    session.addListener(_followJump);
    _followJump();
  }
  final AppStores stores;

  /// Says what did not work (NT3).
  final ValueChanged<String> onError;

  final _Drafts _drafts = _Drafts();

  /// What was entered for a coming set and is still being stored.
  final _pending = <String, SetEntry>{};
  final _bests = <String, ExerciseBest?>{};

  /// Kept beyond the page, so that a break that is opened again still has its
  /// medal and does not play it again.
  static final _lastLogged = Expando<LoggedSet>();

  Listenable get drafts => _drafts;

  /// The logged set that is a great jump (CO7), if one is.
  ({String setId, double percent})? get jump => _jump;
  ({String setId, double percent})? _jump;
  String? _logged;
  Future<void> _dumbbellWrites = Future.value();
  var _disposed = false;
  final Logger _logger = Logger('RunningController');
  String? _correcting;
  String? _logging;
  Timer? _lock;

  SessionStore get session => stores.session;
  RunningWorkout? get workout => session.current;
  WeightUnit get unit => stores.profile.profile?.unit ?? WeightUnit.kg;

  /// Only when another set was logged or one was corrected. It looks through
  /// all workouts, which can take longer than a frame has, so it waits for the
  /// frame to be drawn.
  void _followJump() {
    final logged = [
      for (final e in workout?.exercises ?? const <SessionExercise>[])
        for (final s in e.sets)
          if (s.logged case final set?)
            '${s.id} ${set.kg} ${set.reps} ${set.kind.name}',
    ].join(',');
    if (logged == _logged) return;
    _logged = logged;
    SchedulerBinding.instance
      ..addPostFrameCallback((_) => _findJump())
      ..scheduleFrame();
  }

  void _findJump() {
    if (_disposed) return;
    final found = _greatJump();
    if (found == _jump) return;
    _jump = found;
    notifyListeners();
  }

  ({String setId, double percent})? _greatJump() {
    final workout = this.workout;
    if (workout == null) return null;
    // As if it was finished now.
    final jump = stores.insights.jumpOf(session.preview());
    if (jump == null) return null;
    final sets = [
      for (final e in workout.exercises)
        if (e.exercise.id == jump.moment.exercise!.id)
          for (final s in e.sets)
            if (s.logged != null && s.kind.isMeasured) s,
    ];
    if (sets.isEmpty) return null;
    final top = sets.reduce((a, b) => b.logged!.kg > a.logged!.kg ? b : a);
    return (setId: top.id, percent: jump.moment.gainPercent!);
  }

  /// Read once for each exercise, as a turning wheel asks often.
  ExerciseBest? bestOf(String exerciseId) => _bests.containsKey(exerciseId)
      ? _bests[exerciseId]
      : _bests[exerciseId] = stores.insights.bestOf(exerciseId);

  LoggedSet? get lastLogged => _lastLogged[session];

  void noteLogged(String setId) => _lastLogged[session] = LoggedSet(setId);

  SessionExercise? exercise(String id) =>
      workout?.exercises.where((e) => e.id == id).firstOrNull;

  SessionSet? setOf(String exerciseId, String setId) =>
      exercise(exerciseId)?.sets.where((s) => s.id == setId).firstOrNull;

  /// The set of [exercise] that is being corrected, if one is.
  SessionSet? correctingIn(SessionExercise exercise) => exercise.sets
      .where((s) => s.id == _correcting && s.logged != null)
      .firstOrNull;

  /// The set that has the wheels: the corrected one, else the first open one.
  SessionSet? activeSet(SessionExercise exercise) =>
      correctingIn(exercise) ??
      exercise.sets.where((s) => s.logged == null).firstOrNull;

  /// The values [set] shows while it has the wheels.
  SetEntry entryOf(SessionSet set) =>
      _pending[set.id] ?? session.draftOf(set) ?? set.logged ?? _startOf(set);

  /// See [strengthStart]. Cardio starts as it was planned.
  SetEntry _startOf(SessionSet set) {
    final info = workout?.exercises
        .where((e) => e.sets.any((s) => s.id == set.id))
        .firstOrNull
        ?.exercise;
    return info == null || info.kind == ExerciseKind.cardio
        ? set.planned
        : strengthStart(info, set, unit);
  }

  /// Like [entryOf], with the effort level that is logged, see [cardioEntry].
  SetEntry cardioEntryOf(SessionExercise exercise, SessionSet set) =>
      cardioEntry(exercise.exercise, set, entryOf(set));

  void change(SessionSet set, SetEntry entry) {
    final hadDraft = session.draftOf(set) != null;
    session.keepDraft(set, entry);
    // Only the first change or a return to the logged values resizes the card.
    if (set.logged != null && hadDraft != (session.draftOf(set) != null)) {
      notifyListeners();
    }
    _drafts._changed();
  }

  /// Whether [set] is still to come, after the one with the wheels.
  bool isAhead(String exerciseId, SessionSet set) {
    final exercise = this.exercise(exerciseId);
    return exercise != null &&
        set.logged == null &&
        activeSet(exercise)?.id != set.id;
  }

  /// Takes what a field or picker says: for a coming set it is stored at once,
  /// else it stays on the wheels until it is logged or saved.
  void enter(String exerciseId, SessionSet set, SetEntry entry) =>
      isAhead(exerciseId, set)
      ? unawaited(changeAhead(exerciseId, set, entry))
      : change(set, entry);

  /// Opens a logged set for correcting.
  void correct(SessionSet set) {
    _take([set]);
    _drafts._changed();
    _correct(set.id);
  }

  /// Forgets what was entered for [sets] and returns it. Without a
  /// notification: the store is about to change what is shown.
  Map<SessionSet, SetEntry> _take(List<SessionSet> sets) {
    final taken = {for (final set in sets) set: ?session.draftOf(set)};
    for (final set in sets) {
      session.keepDraft(set, null);
    }
    return taken;
  }

  /// A button of the card. A second tap right after a set was logged or the
  /// clock was started or stopped would hit what has just taken its place, so
  /// it does nothing.
  void press(VoidCallback action) {
    if (!(_lock?.isActive ?? false)) action();
  }

  void _lockButtons() {
    _lock?.cancel();
    _lock = Timer(ZMotion.tapGuard, () {});
  }

  /// Closes the corrected set. What was not saved is forgotten.
  void closeCorrection() => _correct(null);

  void _correct(String? setId) {
    if (_correcting == setId) return;
    final left = [
      for (final e in workout?.exercises ?? const <SessionExercise>[])
        for (final s in e.sets)
          if (s.id == _correcting && s.logged != null) s,
    ];
    _take(left);
    _correcting = setId;
    notifyListeners();
  }

  /// False while the clock of another exercise runs: one thing at a time.
  bool canLog(String exerciseId) {
    final running = session.cardio;
    return running == null || running.exerciseId == exerciseId;
  }

  /// Logs [setId] with what its wheels show. A second tap on the same button,
  /// before the screen shows the next set, does nothing.
  Future<void> log(String exerciseId, String setId, {SetEntry? entry}) async {
    if (!canLog(exerciseId)) return;
    final exercise = this.exercise(exerciseId);
    final open = exercise?.sets.where((s) => s.logged == null).firstOrNull;
    if (open == null || open.id != setId || _logging == setId) return;

    _logging = setId;
    _lockButtons();
    final values = entry ?? entryOf(open);
    // The next sets take over the weight of a normal one, so what was turned
    // there is void.
    final turned = _take(open.kind.isMeasured ? exercise!.sets : [open]);
    final done = await _run(
      () => session.logSet(exerciseId, values),
      "Couldn't log the set",
    );
    // What was entered stays on screen when it could not be stored (NT3).
    if (!done) turned.forEach(change);
    _logging = null;
  }

  /// Saves a corrected set. The rest does not start again.
  Future<void> save(
    String exerciseId,
    SessionSet set, {
    SetEntry? entry,
  }) async {
    _lockButtons();
    final values = entry ?? entryOf(set);
    final turned = _take([set]);
    final wasCorrecting = _correcting;
    _correct(null);
    final done = await _run(
      () => session.correctSet(exerciseId, set.id, values),
      "Couldn't save the set",
    );
    if (done) return;
    turned.forEach(change);
    _correct(wasCorrecting);
  }

  Future<void> select(String exerciseId) async {
    _correct(null);
    await _run(
      () => session.selectExercise(exerciseId),
      "Couldn't open the exercise",
    );
  }

  /// Puts the exercise at [to] among all exercises.
  Future<void> move(String exerciseId, int to) async {
    _correct(null);
    await _run(
      () => session.moveExercise(exerciseId, to),
      "Couldn't move the exercise",
    );
  }

  /// The plates tapped for [exerciseId], in the shown unit.
  void keepPlates(String exerciseId, List<double>? plates) {
    if (plates == null && session.platesOf(exerciseId) == null) return;
    session.keepPlates(exerciseId, plates);
  }

  Future<void> setLoadsPlates(String id, bool value) => _run(
    () => stores.exercises.setLoadsPlates(id, value),
    "Couldn't change the machine",
  );

  /// The highest level of the cardio machines of the gym.
  int get highestLevel =>
      stores.profile.profile?.highestLevel ?? usualHighestLevel;

  Dumbbells get dumbbells =>
      stores.profile.profile?.dumbbells ?? Dumbbells.usual(unit);

  /// The changes come faster than they are written, so each is on top of the
  /// one before.
  Future<void> setDumbbells(Dumbbells next) =>
      _dumbbellWrites = _dumbbellWrites.then(
        (_) => _run(() async {
          final profile = stores.profile.profile;
          if (profile == null) return;
          await stores.profile.save(profile.withDumbbells(next));
          _drafts._changed();
        }, "Couldn't save the change"),
      );

  /// An open set goes on showing the values it showed, also where another
  /// kind would start it with others.
  Future<void> setKind(String exerciseId, String setId, SetKind kind) async {
    final set = setOf(exerciseId, setId);
    if (set == null) return;
    final shown = set.logged == null ? entryOf(set) : null;
    final done = await _run(
      () => session.setKind(exerciseId, setId, kind),
      "Couldn't change the set",
    );
    final changed = setOf(exerciseId, setId);
    if (!done || shown == null || changed == null) return;
    final now = entryOf(changed);
    if (now.kg != shown.kg || now.reps != shown.reps) {
      change(changed, shown.copyWith(kind: kind));
    }
  }

  Future<void> addSet(
    String exerciseId, [
    SetKind kind = SetKind.normal,
  ]) async {
    _correct(null);
    await _run(
      () => session.addSet(exerciseId, kind: kind),
      "Couldn't add a set",
    );
  }

  /// Null when it did not work. Without [setId] the last open set goes.
  Future<Undo?> removeSet(String exerciseId, {String? setId}) async {
    if (setId == null || setId == _correcting) _correct(null);
    Undo? undo;
    await _run(
      () async => undo = await session.removeSet(exerciseId, setId: setId),
      "Couldn't remove the set",
    );
    return undo;
  }

  /// Changes what a set that is not logged starts with.
  Future<void> changeAhead(
    String exerciseId,
    SessionSet set,
    SetEntry entry,
  ) async {
    // The wheel turns on before this is stored.
    _pending[set.id] = entry;
    _drafts._changed();
    final done = await _run(
      () => session.changeSet(exerciseId, set.id, entry),
      "Couldn't change the set",
    );
    if (identical(_pending[set.id], entry)) _pending.remove(set.id);
    // The fields go back to what is stored.
    if (!done && !_disposed) _drafts._changed();
  }

  Future<void> add(ExerciseInfo exercise) =>
      _run(() => session.addExercise(exercise), "Couldn't add the exercise");

  /// Adds the exercises chosen in the picker.
  Future<void> addChosen(List<String> ids) async {
    for (final id in ids) {
      final exercise = stores.exercises.byId(id);
      if (exercise != null) await add(exercise);
    }
  }

  Future<void> swap(String exerciseId, ExerciseInfo replacement) async {
    _correct(null);
    await _run(
      () => session.swapExercise(exerciseId, replacement),
      "Couldn't swap the exercise",
    );
  }

  /// Null when it did not work.
  Future<Undo?> remove(String exerciseId) async {
    _correct(null);
    Undo? undo;
    await _run(
      () async => undo = await session.removeExercise(exerciseId),
      "Couldn't remove the exercise",
    );
    return undo;
  }

  Future<void> undo(Undo undo) => _run(undo, "Couldn't undo");

  /// The offer above the exercises, see [SessionStore.lighter].
  Lighter? get lighter => session.lighter;

  Future<void> chooseLighter(int percent) =>
      _run(() => session.chooseLighter(percent), "Couldn't change the weights");

  Future<void> extendRest() =>
      _run(() async => session.extendRest(), "Couldn't extend the rest");

  Future<void> skipRest() =>
      _run(() async => session.skipRest(), "Couldn't skip the rest");

  /// Starting the clock ends the rest.
  Future<void> startCardio(String exerciseId) async {
    _lockButtons();
    if (session.rest != null) await skipRest();
    await _run(
      () => session.startCardio(exerciseId),
      "Couldn't start the clock",
    );
  }

  Future<void> pauseCardio() {
    _lockButtons();
    return _run(session.pauseCardio, "Couldn't pause the clock");
  }

  /// True when the workout is gone.
  Future<bool> discard() =>
      _run(session.discard, "Couldn't discard the workout");

  Future<bool> _run(Future<void> Function() action, String failure) async {
    try {
      await action();
      return true;
    } catch (error, stackTrace) {
      _logger.severe(failure, error, stackTrace);
      onError(failure);
      return false;
    }
  }

  @override
  void dispose() {
    _lock?.cancel();
    stores.insights.removeListener(_bests.clear);
    session.removeListener(_followJump);
    _disposed = true;
    _drafts.dispose();
    super.dispose();
  }
}

/// The set that was logged last, and the break that followed it.
// policy: allow-public-api read by the new best of the break
class LoggedSet {
  LoggedSet(this.setId);
  final String setId;

  /// The start of its rest.
  DateTime? restStartedAt;

  var announced = false;
  var played = false;
}

/// Tells that an entered value changed.
class _Drafts extends ChangeNotifier {
  void _changed() => notifyListeners();
}
