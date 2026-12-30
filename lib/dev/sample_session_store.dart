import 'dart:math';

import '../domain/cover.dart';
import '../domain/exercise.dart';
import '../domain/history.dart';
import '../domain/lighter.dart';
import '../domain/plan.dart';
import '../domain/plan_trace.dart';
import '../domain/profile.dart';
import '../domain/session.dart';
import '../domain/set_start.dart';
import '../domain/similarity.dart';
import '../domain/still_on.dart';
import '../domain/stores.dart';
import '../domain/time_away.dart';
import 'sample_data.dart';
import 'sample_library_stores.dart';

// policy: allow-public-api one of the sample stores.
class SampleSessionStore extends SampleStore implements SessionStore {
  SampleSessionStore(super.data);

  @override
  RunningWorkout? get current {
    final running = data.running;
    final offer = data.lighter;
    if (running == null || offer == null) return running;
    return lighterWorkout(
      running.withExercises([
        for (final e in running.exercises)
          SessionExercise(
            id: e.id,
            exercise: e.exercise,
            sets: e.sets,
            restSeconds: e.restSeconds,
            takesOverWeight: !data.ownWeights.contains(e.id),
            topReps: e.topReps,
          ),
      ]),
      percent: offer.percent,
      unit: data.profile?.unit ?? WeightUnit.kg,
      dumbbells: data.profile?.dumbbells,
    );
  }

  @override
  Lighter? get lighter {
    final workout = current;
    return workout != null && offersLighter(workout) ? data.lighter : null;
  }

  @override
  Future<void> chooseLighter(int percent) async {
    data.command();
    final offer = data.lighter;
    if (offer == null) return;
    data
      ..lighter = (days: offer.days, percent: percent)
      ..changed();
  }

  @override
  PlanTrace? get trace => data.running == null ? null : data.trace;

  /// What the live card brings with [catchUp]. Throws like a failed write.
  void Function()? whenCatchingUp;

  @override
  Future<void> catchUp() async => whenCatchingUp?.call();

  @override
  QuietTime? get quiet {
    final workout = data.running;
    if (workout == null) return null;
    final since = quietSince(
      startedAt: workout.startedAt,
      lastLoggedAt: workout.lastLoggedAt,
      clockSince: cardio?.runningSince,
      keptAt: data.keptAt,
    );
    return (since: since, asked: since == data.askedFor);
  }

  @override
  Future<void> keepGoing() async {
    data.command();
    data
      ..keptAt = data.now()
      ..changed();
  }

  @override
  Future<void> markAsked(DateTime since) async => data.askedFor = since;

  @override
  RestTimer? get rest {
    final rest = data.rest;
    if (rest == null) return null;
    final gone = data.now().difference(rest.endsAt);
    return gone > const Duration(seconds: 10) ? null : rest;
  }

  @override
  String? get restSetId => data.restSetId;

  @override
  CardioClock? get cardio => data.clocks.values
      .map((clock) => cardioOf(clock.exerciseId))
      .nonNulls
      .where((clock) => clock.runningSince != null)
      .firstOrNull;

  @override
  CardioClock? cardioOf(String exerciseId) {
    final exercises = data.running?.exercises ?? const <SessionExercise>[];
    return exercises.any((e) => e.id == exerciseId)
        ? data.clocks[exerciseId]
        : null;
  }

  @override
  Future<void> start(WorkoutPlan plan) async {
    data.command();
    _begin(sessionFromPlan(data, plan, startedAt: data.now()), from: plan);
  }

  @override
  Future<void> startEmpty() async {
    data.command();
    final draft = SamplePlanStore(data).draftPlan();
    _begin(
      RunningWorkout(
        id: data.nextId('session'),
        name: 'Workout',
        style: draft.style,
        color: draft.color,
        startedAt: data.now(),
        exercises: const [],
        currentExerciseId: null,
      ),
    );
  }

  @override
  Future<void> repeat(PastWorkout workout) async {
    data.command();
    final plan = WorkoutPlan(
      id: workout.planId ?? data.nextId('plan'),
      name: workout.name,
      style: workout.style,
      color: workout.color,
      coverImage: workout.coverImage,
      exercises: [
        for (final exercise in workout.exercises)
          PlannedExercise(
            id: data.nextId('planned'),
            exercise: exercise.exercise,
            sets: exercise.sets,
            restSeconds: data.profile?.restSeconds ?? 120,
          ),
      ],
    );
    _begin(
      // With the values of that workout.
      sessionFromPlan(data, plan, startedAt: data.now(), prefill: false),
      from: data.plans.where((p) => p.id == workout.planId).firstOrNull,
    );
  }

  void _begin(RunningWorkout workout, {WorkoutPlan? from}) {
    if (data.running != null) {
      throw StateError('Another workout is running');
    }
    data
      ..running = workout
      ..lighter = _offerAfterBreak()
      ..trace = from == null ? null : PlanTrace.of(from, workout.exercises)
      ..rest = null
      ..keptAt = null
      ..askedFor = null
      ..clocks.clear()
      ..drafts.clear()
      ..untaken.clear()
      ..plates.clear()
      ..changed();
  }

  Lighter? _offerAfterBreak() {
    final last = data.history.firstOrNull?.startedAt;
    final days = daysAway(last, data.now());
    return days == null ? null : (days: days, percent: usualLighter);
  }

  @override
  Future<void> selectExercise(String exerciseId) async {
    data.command();
    _update(data.running!.exercises, currentId: exerciseId);
  }

  @override
  Future<void> logSet(String exerciseId, SetEntry entry) async {
    data.command();
    final exercise = _exercise(exerciseId);
    final open = exercise.sets.indexWhere((set) => set.logged == null);
    if (open < 0) return;

    final logged = _copyExercise(
      exercise,
      _withTakenOver(exercise, open, entry),
    );
    final exercises = _replaced(logged);
    final now = data.now();
    final strength = exercise.exercise.kind == ExerciseKind.strength;
    final rests =
        strength &&
        exercise.restSeconds > 0 &&
        (data.profile?.restTimer ?? true) &&
        exercises.any((e) => !e.isDone);
    data.rest = rests ? restFrom(now, exercise.restSeconds) : null;
    data.restSetId = exercise.sets[open].id;
    data.clocks.remove(exerciseId);
    _update(
      exercises,
      currentId: logged.isDone ? _nextOpen(exercises, exerciseId) : exerciseId,
      lastLoggedAt: now,
    );
  }

  @override
  Future<void> correctSet(
    String exerciseId,
    String setId,
    SetEntry entry,
  ) async {
    data.command();
    final exercise = _exercise(exerciseId);
    final index = exercise.sets.indexWhere((set) => set.id == setId);
    if (index < 0) return;
    _update(
      _replaced(
        _copyExercise(exercise, _withTakenOver(exercise, index, entry)),
      ),
    );
  }

  /// The sets with [entry] logged at [index]. Open sets that were all planned
  /// with the same weight take it over, unless a later one is logged.
  List<SessionSet> _withTakenOver(
    SessionExercise exercise,
    int index,
    SetEntry entry,
  ) {
    final takesOver =
        exercise.sets[index].kind.isMeasured &&
        !data.ownWeights.contains(exercise.id) &&
        !exercise.sets
            .skip(index + 1)
            .any((set) => set.logged != null && set.kind.isMeasured);
    return [
      for (final (i, set) in exercise.sets.indexed)
        if (i == index)
          _copySet(set, logged: entry.copyWith(kind: set.kind))
        else if (i > index &&
            takesOver &&
            set.kind.isMeasured &&
            !set.hasOwnWeight)
          _taking(set, entry.kg)
        else
          set,
    ];
  }

  SessionSet _taking(SessionSet set, double kg) {
    if (set.logged == null) {
      data.untaken.putIfAbsent(set.id, () => set.planned);
    }
    return _copySet(set, planned: set.planned.copyWith(kg: kg));
  }

  /// The open sets after a logged one was removed: each takes over the weight
  /// still logged before it, else it has its own again.
  List<SessionSet> _withoutTakenOver(List<SessionSet> sets) {
    double? kg;
    return [
      for (final set in sets)
        if (set.logged case final logged?)
          () {
            if (set.kind.isMeasured) kg = logged.kg;
            return set;
          }()
        else if (data.untaken[set.id] case final own? when !set.hasOwnWeight)
          _copySet(set, planned: set.planned.copyWith(kg: kg ?? own.kg))
        else
          set,
    ];
  }

  @override
  Future<void> addSet(
    String exerciseId, {
    SetKind kind = SetKind.normal,
  }) async {
    data.command();
    final exercise = _exercise(exerciseId);
    final normal = kind == SetKind.normal;
    final before =
        (normal
            ? exercise.sets.where((set) => set.kind.isMeasured).lastOrNull
            : exercise.sets.where((set) => set.kind == kind).lastOrNull) ??
        exercise.sets.where((set) => set.kind.isMeasured).lastOrNull ??
        exercise.sets.lastOrNull;
    final place = placeOfAddedSet(
      exercise.kinds,
      kind,
      open: [for (final set in exercise.sets) set.logged == null],
    );
    final last = sameSetOf(
      data.lastSets(exercise.exercise.id, planId: data.running!.planId),
      [...exercise.kinds]..insert(place, kind),
      place,
    );
    var planned = before?.logged ?? before?.planned ?? const SetEntry();
    // A warm-up or wind-down has its own of last time.
    if (!normal && last != null) planned = last;
    final set = SessionSet(
      id: data.nextId('set'),
      planned: planned.copyWith(kind: kind),
      goalReps: normal ? before?.goalReps : planned.reps,
      last: last,
      isPrefilled: normal && (before?.hasOwnWeight ?? false),
      hasOwnWeight:
          normal && before?.logged == null && (before?.hasOwnWeight ?? false),
      hasOwnReps:
          normal && before?.logged == null && (before?.hasOwnReps ?? false),
    );
    _update(
      _replaced(
        _copyExercise(exercise, [...exercise.sets]..insert(place, set)),
      ),
    );
  }

  @override
  Future<Undo> removeSet(String exerciseId, {String? setId}) async {
    data.command();
    final exercise = _exercise(exerciseId);
    final set = setId == null
        ? removableSet(exercise)
        : exercise.sets.where((set) => set.id == setId).firstOrNull;
    if (set == null || exercise.sets.length < 2) return () async {};
    final at = exercise.sets.indexOf(set);
    final before = data.running!.currentExerciseId;
    var sets = [...exercise.sets]..removeAt(at);
    if (set.logged != null && set.kind.isMeasured) {
      sets = _withoutTakenOver(sets);
    }
    final left = _copyExercise(exercise, sets);
    final exercises = _replaced(left);
    final draft = data.drafts.of(set);
    data.drafts.drop([set]);
    final finished = set.logged == null && left.isDone;
    final putBack = _afterRemoval(exercises, exercise, set);
    _update(
      exercises,
      currentId: before == exerciseId && finished
          ? _nextOpen(exercises, exerciseId)
          : before,
    );
    final session = data.running!.id;
    return () async {
      if (data.running?.id != session) return;
      final now = _exercise(exerciseId);
      if (now.sets.any((s) => s.id == set.id)) return;
      final back = [...now.sets]..insert(min(at, now.sets.length), set);
      data.drafts.keep(set, draft);
      putBack();
      _update(
        _replaced(
          _copyExercise(
            now,
            set.logged != null && set.kind.isMeasured
                ? _takenOverAgain(now, back, at)
                : back,
          ),
        ),
        currentId: before,
      );
    };
  }

  /// [sets] with the weight of the logged set at [index] passed on again.
  List<SessionSet> _takenOverAgain(
    SessionExercise exercise,
    List<SessionSet> sets,
    int index,
  ) {
    final place = min(index, sets.length - 1);
    return _withTakenOver(
      _copyExercise(exercise, sets),
      place,
      sets[place].logged!,
    );
  }

  /// Like the real store: ends the clock of the removed set, the break after it
  /// or after the last open one, and the time of the last set.
  void Function() _afterRemoval(
    List<SessionExercise> exercises,
    SessionExercise before,
    SessionSet set,
  ) {
    final sets = exercises.expand((e) => e.sets);
    final isUp = before.sets.where((s) => s.logged == null).firstOrNull == set;
    final clock = isUp ? data.clocks.remove(before.id) : null;
    final ends =
        set.id == data.restSetId || sets.every((s) => s.logged != null);
    final rest = ends ? data.rest : null;
    if (ends) data.rest = null;
    final lastLoggedAt = data.running!.lastLoggedAt;
    final isNoneLogged = sets.every((s) => s.logged == null);
    if (isNoneLogged) _forgetLastLogged();
    final after = data.running!.lastLoggedAt;

    return () {
      if (clock != null) data.clocks.putIfAbsent(before.id, () => clock);
      if (data.running!.lastLoggedAt != after) return;
      _update(data.running!.exercises, lastLoggedAt: lastLoggedAt);
      data.rest ??= rest;
    };
  }

  void _forgetLastLogged() {
    final workout = data.running!;
    data.running = RunningWorkout(
      id: workout.id,
      planId: workout.planId,
      name: workout.name,
      style: workout.style,
      color: workout.color,
      coverImage: workout.coverImage,
      startedAt: workout.startedAt,
      exercises: workout.exercises,
      currentExerciseId: workout.currentExerciseId,
    );
  }

  @override
  Future<void> changeSet(
    String exerciseId,
    String setId,
    SetEntry entry,
  ) async {
    data.command();
    final exercise = _exercise(exerciseId);
    final set = exercise.sets.where((set) => set.id == setId).firstOrNull;
    if (set == null || set.logged != null) return;
    if (exercise.exercise.kind == ExerciseKind.cardio) return;
    data.drafts.drop([set]);
    final shown = strengthStart(
      exercise.exercise,
      current!.exercises
          .firstWhere((e) => e.id == exerciseId)
          .sets
          .firstWhere((s) => s.id == setId),
      data.profile?.unit ?? WeightUnit.kg,
    );
    final isNewWeight = entry.kg != shown.kg;
    if (!isNewWeight && entry.reps == shown.reps) return data.changed();
    final changed = SessionSet(
      id: set.id,
      planned: set.planned.copyWith(
        kg: isNewWeight ? entry.kg : null,
        reps: entry.reps,
      ),
      goalReps: entry.reps == shown.reps ? set.goalReps : entry.reps,
      hasOwnReps: set.hasOwnReps || entry.reps != shown.reps,
      last: set.last,
      isPrefilled: set.isPrefilled || isNewWeight,
      hasOwnWeight: set.hasOwnWeight || isNewWeight,
    );
    _update(
      _replaced(
        _copyExercise(exercise, [
          for (final s in exercise.sets) s.id == setId ? changed : s,
        ]),
      ),
    );
  }

  @override
  Future<void> setKind(String exerciseId, String setId, SetKind kind) async {
    data.command();
    final exercise = _exercise(exerciseId);
    final kinds = [
      for (final set in exercise.sets) set.id == setId ? kind : set.kind,
    ];
    final history = data.lastSets(
      exercise.exercise.id,
      planId: data.running!.planId,
    );
    _update(
      _replaced(
        _copyExercise(exercise, [
          for (final (index, set) in exercise.sets.indexed)
            SessionSet(
              id: set.id,
              planned: set.planned.copyWith(kind: kinds[index]),
              logged: set.logged?.copyWith(kind: kinds[index]),
              goalReps: set.goalReps,
              isPrefilled: set.isPrefilled,
              hasOwnWeight: set.hasOwnWeight,
              hasOwnReps: set.hasOwnReps,
              last: sameSetOf(history, kinds, index),
            ),
        ]),
      ),
    );
  }

  @override
  Future<void> addExercise(ExerciseInfo exercise) async {
    data.command();
    final added = sessionExercise(
      data,
      plannedExercise(data, exercise),
      planId: data.running!.planId,
    );
    final currentId = data.running!.currentExerciseId;
    final keep = currentId != null && !_exercise(currentId).isDone;
    _update([
      ...data.running!.exercises,
      added,
    ], currentId: keep ? currentId : added.id);
  }

  @override
  Future<void> swapExercise(String exerciseId, ExerciseInfo replacement) async {
    data.command();
    final old = _exercise(exerciseId);
    final done = old.sets.where((set) => set.logged != null).toList();
    // A switched exercise keeps the way, with its own weight.
    final added = sessionExercise(
      data,
      plannedExercise(data, replacement, usual: false).copyWith(
        way: old.topReps == null ? null : WeightWay.climbs,
        topReps: old.topReps,
      ),
      planId: data.running!.planId,
    );
    data.switches.add(
      ExerciseSwitch(from: old.exercise.id, to: replacement.id, at: data.now()),
    );
    data.plates.remove(exerciseId);
    data.clocks.remove(exerciseId);
    data.drafts.drop(old.sets);
    data.trace = data.trace?.switched(
      old.id,
      added.id,
      oldStays: done.isNotEmpty,
    );
    _update([
      for (final exercise in data.running!.exercises)
        if (exercise.id != exerciseId)
          exercise
        else ...[
          if (done.isNotEmpty) _copyExercise(old, done),
          added,
        ],
    ], currentId: added.id);
  }

  @override
  Future<Undo> removeExercise(String exerciseId) async {
    data.command();
    final before = data.running!;
    data.drafts.drop(_exercise(exerciseId).sets);
    final left = [
      for (final exercise in before.exercises)
        if (exercise.id != exerciseId) exercise,
    ];
    _update(
      left,
      currentId: before.currentExerciseId == exerciseId
          ? _nextOpen(left, exerciseId)
          : before.currentExerciseId,
    );
    final removed = before.exercises.indexWhere((e) => e.id == exerciseId);
    final exercise = before.exercises[removed];
    return () async {
      final exercises = [...data.running!.exercises];
      exercises.insert(min(removed, exercises.length), exercise);
      _update(exercises, currentId: before.currentExerciseId);
    };
  }

  @override
  Future<void> moveExercise(String exerciseId, int to) async {
    data.command();
    final all = data.running!.exercises;
    final moved = _exercise(exerciseId);
    if (moved.isDone) return;
    final done = [
      for (final exercise in all)
        if (exercise.isDone) exercise,
    ];
    final exercises = [
      ...done,
      for (final exercise in all)
        if (!exercise.isDone && exercise.id != exerciseId) exercise,
    ];
    final place = to.clamp(done.length, exercises.length);
    exercises.insert(place, moved);
    final currentId = data.running!.currentExerciseId;
    final current = exercises.indexWhere((e) => e.id == currentId);
    _update(exercises, currentId: place < current ? exerciseId : currentId);
  }

  @override
  List<double>? platesOf(String exerciseId) => data.plates[exerciseId];

  @override
  void keepPlates(String exerciseId, List<double>? plates) {
    data.command();
    if (plates == null) {
      data.plates.remove(exerciseId);
    } else {
      data.plates[exerciseId] = List.unmodifiable(plates);
    }
    data.changed();
  }

  @override
  SetEntry? draftOf(SessionSet set) => data.drafts.of(set);

  @override
  void keepDraft(SessionSet set, SetEntry? entry) =>
      data.drafts.keep(set, entry);

  @override
  void extendRest([int seconds = 30]) {
    data.command();
    final running = rest;
    if (running == null) return;
    final now = data.now();
    final from = running.endsAt.isAfter(now) ? running.endsAt : now;
    data.rest = RestTimer(
      startedAt: running.startedAt,
      endsAt: from.add(Duration(seconds: seconds)),
    );
    data.changed();
  }

  @override
  void skipRest() {
    data.command();
    data.rest = null;
    data.changed();
  }

  @override
  Future<void> startCardio(String exerciseId) async {
    data.command();
    final old = data.clocks[exerciseId];
    if (old?.runningSince != null) return;
    _pauseClocks();
    data.clocks[exerciseId] = CardioClock(
      exerciseId: exerciseId,
      elapsed: old?.elapsed ?? Duration.zero,
      runningSince: data.now(),
    );
    data.changed();
  }

  @override
  Future<void> pauseCardio() async {
    data.command();
    if (cardio == null) return;
    _pauseClocks();
    data.changed();
  }

  void _pauseClocks() {
    final time = data.now();
    data.clocks.updateAll((_, clock) => clock.pausedAt(time));
  }

  @override
  PastWorkout preview({int? minutes}) {
    final workout = data.running!;
    final ran = data.now().difference(workout.startedAt).inSeconds;
    return PastWorkout(
      id: workout.id,
      planId: workout.planId,
      name: workout.name,
      style: workout.style,
      color: workout.color,
      coverImage: workout.coverImage,
      startedAt: workout.startedAt,
      minutes: minutes ?? (ran / 60).ceil().clamp(1, 300),
      exercises: List.unmodifiable([
        for (final exercise in workout.exercises)
          if (exercise.sets.any((set) => set.logged != null))
            PastExercise(
              id: exercise.id,
              exercise: exercise.exercise,
              sets: List.unmodifiable([
                for (final set in exercise.sets) ?set.logged,
              ]),
            ),
      ]),
    );
  }

  @override
  Future<PastWorkout> finish(FinishDetails details) async {
    data.command();
    final done = preview(minutes: details.minutes);
    final saved = PastWorkout(
      id: done.id,
      planId: done.planId,
      name: done.name,
      style: done.style,
      color: done.color,
      coverImage: done.coverImage,
      startedAt: done.startedAt,
      minutes: done.minutes,
      exercises: done.exercises,
      mood: details.mood,
      note: details.note,
    );
    data.addWorkout(saved);
    final weight = details.bodyWeightKg;
    if (weight != null) data.putBodyWeight(weight);
    _end();
    return saved;
  }

  @override
  Future<void> discard() async {
    data.command();
    _end();
    if (discardTakes case final wait?) await Future<void>.delayed(wait);
  }

  /// How long the store is still busy once the discarded workout is gone.
  Duration? discardTakes;

  void _end() {
    data
      ..running = null
      ..trace = null
      ..rest = null
      ..keptAt = null
      ..askedFor = null
      ..clocks.clear()
      ..drafts.clear()
      ..untaken.clear()
      ..plates.clear()
      ..changed();
  }

  SessionExercise _exercise(String id) =>
      data.running!.exercises.firstWhere((exercise) => exercise.id == id);

  List<SessionExercise> _replaced(SessionExercise changed) => [
    for (final exercise in data.running!.exercises)
      exercise.id == changed.id ? changed : exercise,
  ];

  /// The first unfinished exercise after [afterId], else the first of all.
  String? _nextOpen(List<SessionExercise> exercises, String afterId) {
    final after = exercises.indexWhere((e) => e.id == afterId) + 1;
    for (final exercise in [...exercises.skip(after), ...exercises]) {
      if (!exercise.isDone) return exercise.id;
    }
    return exercises.lastOrNull?.id;
  }

  void _update(
    List<SessionExercise> exercises, {
    String? currentId,
    DateTime? lastLoggedAt,
  }) {
    final workout = data.running!;
    final wanted = currentId ?? workout.currentExerciseId;
    final exists = exercises.any((e) => e.id == wanted);
    data.running = RunningWorkout(
      id: workout.id,
      planId: workout.planId,
      name: workout.name,
      style: workout.style,
      color: workout.color,
      coverImage: workout.coverImage,
      startedAt: workout.startedAt,
      exercises: List.unmodifiable(exercises),
      currentExerciseId: exists ? wanted : exercises.firstOrNull?.id,
      lastLoggedAt: lastLoggedAt ?? workout.lastLoggedAt,
    );
    data.changed();
  }
}

// policy: allow-public-api the rest after a logged set.
RestTimer restFrom(DateTime start, int seconds) => RestTimer(
  startedAt: start,
  endsAt: start.add(Duration(seconds: seconds)),
);

/// An exercise of a running workout, with what was done the last time. With
/// [prefill] its sets start with that, see [setStarts].
// policy: allow-public-api used to start and to extend a running workout.
SessionExercise sessionExercise(
  SampleData data,
  PlannedExercise planned, {
  String? planId,
  bool prefill = true,
}) {
  final last = data.lastSets(planned.exercise.id, planId: planId);
  final id = data.nextId('exercise');
  final sets = planned.exercise.kind == ExerciseKind.cardio || !prefill
      ? planned.sets
      : [
          for (final set in setStarts(
            planned.sets,
            way: planned.way,
            topReps: planned.range,
            last: last,
            equipment: planned.exercise.equipment,
            unit: data.profile?.unit ?? WeightUnit.kg,
            dumbbells: data.profile?.dumbbells,
          ))
            set.start,
        ];
  final normal = measuredSets(sets);
  if (normal.any((set) => set.kg != normal.first.kg)) {
    data.ownWeights.add(id);
  }
  final kinds = [for (final set in sets) set.kind];
  return SessionExercise(
    id: id,
    exercise: planned.exercise,
    restSeconds: planned.restSeconds,
    topReps: planned.range,
    sets: List.unmodifiable([
      for (final (index, set) in sets.indexed)
        SessionSet(
          id: data.nextId('set'),
          planned: set,
          goalReps: planned.sets[index].reps,
          isPrefilled: prefill && last.isNotEmpty,
          last: sameSetOf(last, kinds, index),
        ),
    ]),
  );
}

/// [logged] holds (reps, kg) for the first sets of the first exercises. The
/// first unfinished exercise is the current one.
// policy: allow-public-api used by the start commands and the running variant.
RunningWorkout sessionFromPlan(
  SampleData data,
  WorkoutPlan plan, {
  required DateTime startedAt,
  CoverStyle? style,
  List<List<(int, double)>> logged = const [],
  DateTime? lastLoggedAt,
  bool prefill = true,
}) {
  final exercises = [
    for (final (row, planned) in plan.exercises.indexed)
      _withLogged(
        sessionExercise(data, planned, planId: plan.id, prefill: prefill),
        row < logged.length ? logged[row] : const [],
      ),
  ];
  final open = exercises.where((exercise) => !exercise.isDone);
  return RunningWorkout(
    id: data.nextId('session'),
    planId: plan.id,
    name: plan.name.isEmpty ? 'Workout' : plan.name,
    style: style ?? plan.style,
    color: plan.color,
    coverImage: plan.coverImage,
    startedAt: startedAt,
    exercises: List.unmodifiable(exercises),
    currentExerciseId: (open.firstOrNull ?? exercises.lastOrNull)?.id,
    lastLoggedAt: lastLoggedAt,
  );
}

SessionExercise _withLogged(
  SessionExercise exercise,
  List<(int, double)> logged,
) => _copyExercise(exercise, [
  for (final (index, set) in exercise.sets.indexed)
    index < logged.length
        ? _copySet(
            set,
            logged: SetEntry.strength(
              reps: logged[index].$1,
              kg: logged[index].$2,
              kind: set.kind,
            ),
          )
        : set,
]);

SessionExercise _copyExercise(
  SessionExercise exercise,
  List<SessionSet> sets,
) => SessionExercise(
  id: exercise.id,
  exercise: exercise.exercise,
  restSeconds: exercise.restSeconds,
  topReps: exercise.topReps,
  sets: List.unmodifiable(sets),
);

SessionSet _copySet(SessionSet set, {SetEntry? planned, SetEntry? logged}) =>
    SessionSet(
      id: set.id,
      planned: planned ?? set.planned,
      logged: logged ?? set.logged,
      last: set.last,
      goalReps: set.goalReps,
      isPrefilled: set.isPrefilled,
      hasOwnWeight: set.hasOwnWeight,
      hasOwnReps: set.hasOwnReps,
    );
