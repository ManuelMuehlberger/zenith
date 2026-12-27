import '../domain/cover.dart';
import '../domain/dumbbells.dart';
import '../domain/exercise.dart';
import '../domain/history.dart';
import '../domain/plan.dart';
import '../domain/profile.dart';
import '../domain/session.dart';
import '../domain/set_start.dart';
import '../models/workout.dart';
import '../models/workout_exercise.dart';
import '../models/workout_set.dart';
import '../services/workout_session_service.dart';
import 'exercise_mapping.dart';

// Between the stored workout of the services and the domain types. Planned
// values are the target columns, logged ones the actual columns.

CoverStyle _styleOf(Workout workout) =>
    CoverStyle.values.asNameMap()[workout.coverStyle] ?? CoverStyle.mosaic;

CoverColor _colorOf(Workout workout) =>
    CoverColor.values.asNameMap()[workout.coverColor] ?? CoverColor.orange;

ExerciseInfo _infoOf(WorkoutExercise exercise) {
  final detail = exercise.exerciseDetail;
  // The details are missing only if the exercises could not be read.
  if (detail == null) {
    return ExerciseInfo(
      id: exercise.exerciseSlug,
      name: exercise.exerciseSlug,
      kind: ExerciseKind.strength,
      equipment: Equipment.bodyweight,
    );
  }
  return exerciseInfoOf(detail);
}

SetEntry plannedEntryOf(WorkoutSet set) => SetEntry(
  kind: set.kind,
  reps: set.targetReps ?? 0,
  kg: set.targetWeight ?? 0,
  seconds: set.targetDurationSeconds ?? 0,
  level: set.targetDifficulty ?? 0,
);

SetEntry _plannedInSession(WorkoutExercise exercise, int index) =>
    plannedEntryOf(
      exercise.sets[index].copyWith(
        targetReps:
            exercise.sets[index].changedReps ?? exercise.sets[index].reps,
        targetWeight: exercise.plannedWeightOf(index),
      ),
    );

/// What the sets of [planned] start with where [last] says so, else null. See
/// [setStarts].
List<SetPrefill?> prefillsOf(
  List<SetEntry> planned, {
  required ExerciseInfo exercise,
  required WeightWay way,
  required int? topReps,
  required List<SetEntry> last,
  required WeightUnit unit,
  Dumbbells? dumbbells,
}) {
  if (exercise.kind == ExerciseKind.cardio || last.isEmpty) {
    return List.filled(planned.length, null);
  }
  final starts = setStarts(
    planned,
    way: way,
    topReps: topReps,
    last: last,
    equipment: exercise.equipment,
    unit: unit,
    dumbbells: dumbbells,
  );
  return [
    for (final set in starts) (reps: set.start.reps, weight: set.start.kg),
  ];
}

SetEntry loggedEntryOf(WorkoutSet set) => SetEntry(
  kind: set.kind,
  reps: set.actualReps ?? 0,
  kg: set.actualWeight ?? 0,
  seconds: set.actualDurationSeconds ?? 0,
  level: set.actualDifficulty ?? 0,
);

/// The values to store for a logged [entry].
SetValues setValuesOf(SetEntry entry, {required bool isCardio}) => (
  reps: isCardio ? null : entry.reps,
  weight: isCardio ? null : entry.kg,
  durationSeconds: isCardio ? entry.seconds : null,
  difficulty: isCardio && entry.level > 0 ? entry.level : null,
);

SetTarget setTargetOf(
  SetEntry entry, {
  required bool isCardio,
  required int restSeconds,
}) => (
  reps: isCardio ? null : entry.reps,
  weight: isCardio ? null : entry.kg,
  restSeconds: restSeconds,
  durationSeconds: isCardio ? entry.seconds : null,
  difficulty: isCardio && entry.level > 0 ? entry.level : null,
  kind: entry.kind,
);

WorkoutExercise _templateExercise(
  String templateId,
  String slug,
  List<SetTarget> targets, {
  WeightWay way = WeightWay.last,
  int? topReps,
  List<SetPrefill?> starts = const [],
}) {
  final exercise = WorkoutExercise(
    workoutTemplateId: templateId,
    exerciseSlug: slug,
    weightWay: way,
    topReps: topReps,
  );
  return exercise.copyWith(
    sets: [
      for (final (index, target) in targets.indexed)
        WorkoutSet(
          workoutExerciseId: exercise.id,
          setIndex: index,
          targetReps: target.reps,
          targetWeight: target.weight,
          targetRestSeconds: target.restSeconds,
          targetDurationSeconds: target.durationSeconds,
          targetDifficulty: target.difficulty,
          kind: target.kind,
          startReps: starts.elementAtOrNull(index)?.reps,
          startWeight: starts.elementAtOrNull(index)?.weight,
        ),
    ],
  );
}

/// The template the service starts a plan from. Its id is the plan's.
/// [prefill] says what the sets of an exercise start with.
Workout templateOfPlan(
  WorkoutPlan plan, {
  List<SetPrefill?> Function(PlannedExercise planned)? prefill,
}) => Workout(
  id: plan.id,
  name: plan.name,
  folderId: plan.folderId,
  coverStyle: plan.style.name,
  coverColor: plan.color.name,
  coverImage: plan.coverImage,
  exercises: [
    for (final planned in plan.exercises)
      _templateExercise(
        plan.id,
        planned.exercise.id,
        [
          for (final set in planned.sets)
            setTargetOf(
              set,
              isCardio: planned.exercise.kind == ExerciseKind.cardio,
              restSeconds: planned.restSeconds,
            ),
        ],
        way: planned.way,
        topReps: planned.range,
        starts: prefill?.call(planned) ?? const [],
      ),
  ],
);

/// A template that plans what was logged in [past].
Workout templateOfPast(
  PastWorkout past, {
  required int Function(String slug) restSecondsFor,
}) {
  final id = past.planId ?? past.id;
  return Workout(
    id: id,
    name: past.name,
    coverStyle: past.style.name,
    coverColor: past.color.name,
    coverImage: past.coverImage,
    exercises: [
      for (final done in past.exercises)
        _templateExercise(id, done.exercise.id, [
          for (final set in done.sets)
            setTargetOf(
              set,
              isCardio: done.exercise.kind == ExerciseKind.cardio,
              restSeconds: restSecondsFor(done.exercise.id),
            ),
        ]),
    ],
  );
}

/// [last] holds the sets of the last time, by exercise slug.
RunningWorkout runningWorkoutOf(
  Workout session, {
  required String? currentExerciseId,
  required DateTime? lastLoggedAt,
  required Map<String, List<SetEntry>> last,
  required int defaultRestSeconds,
}) => RunningWorkout(
  id: session.id,
  planId: session.templateId,
  name: session.name,
  style: _styleOf(session),
  color: _colorOf(session),
  coverImage: session.coverImage,
  startedAt: session.startedAt!,
  currentExerciseId: currentExerciseId,
  lastLoggedAt: lastLoggedAt,
  exercises: List.unmodifiable([
    for (final exercise in session.exercises)
      SessionExercise(
        id: exercise.id,
        exercise: _infoOf(exercise),
        restSeconds:
            exercise.sets.firstOrNull?.targetRestSeconds ?? defaultRestSeconds,
        takesOverWeight: exercise.isPlannedUniform,
        topReps: exercise.weightWay == WeightWay.climbs
            ? exercise.topReps
            : null,
        sets: _sessionSets(exercise, last[exercise.exerciseSlug] ?? const []),
      ),
  ]),
);

List<SessionSet> _sessionSets(WorkoutExercise exercise, List<SetEntry> last) {
  final kinds = [for (final set in exercise.sets) set.kind];
  return List.unmodifiable([
    for (final (index, set) in exercise.sets.indexed)
      SessionSet(
        id: set.id,
        planned: _plannedInSession(exercise, index),
        goalReps: set.changedReps ?? set.targetReps ?? 0,
        isPrefilled: set.startWeight != null || set.changedWeight != null,
        hasOwnWeight: set.changedWeight != null,
        hasOwnReps: set.changedReps != null,
        logged: set.isCompleted ? loggedEntryOf(set) : null,
        last: sameSetOf(last, kinds, index),
      ),
  ]);
}

/// The logged sets of [workout]. Exercises without any are left out.
// policy: allow-public-api also maps finished workouts for the history.
PastWorkout pastWorkoutOf(Workout workout, {required int minutes}) =>
    PastWorkout(
      id: workout.id,
      planId: workout.templateId,
      name: workout.name,
      style: _styleOf(workout),
      color: _colorOf(workout),
      coverImage: workout.coverImage,
      startedAt: workout.startedAt!,
      minutes: minutes,
      mood: workout.mood,
      note: workout.notes ?? '',
      exercises: List.unmodifiable([
        for (final exercise in workout.exercises)
          if (exercise.sets.any((set) => set.isCompleted))
            PastExercise(
              id: exercise.id,
              exercise: _infoOf(exercise),
              sets: List.unmodifiable([
                for (final set in exercise.sets)
                  if (set.isCompleted) loggedEntryOf(set),
              ]),
              restSeconds: exercise.sets
                  .map((set) => set.targetRestSeconds)
                  .nonNulls
                  .firstOrNull,
              plannedSets: exercise.sets
                  .where((set) => set.kind.isMeasured)
                  .length,
            ),
      ]),
    );
