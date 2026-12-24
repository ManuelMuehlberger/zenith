import 'dart:convert';

import 'package:uuid/uuid.dart';

import '../domain/cover.dart';
import '../domain/exercise.dart';
import '../domain/plan.dart';
import '../models/workout_exercise.dart';
import '../models/workout_set.dart';
import '../models/workout_template.dart';
import '../services/dao/plan_dao.dart';
import 'session_mapping.dart';

// Between a stored template and a plan.

/// A workout without a name cannot be read back from the history.
const unnamedWorkout = 'Workout';

ExerciseInfo _unknown(String slug) => ExerciseInfo(
  id: slug,
  name: slug,
  kind: ExerciseKind.strength,
  equipment: Equipment.bodyweight,
);

PlannedExercise _plannedOf(
  WorkoutExercise stored, {
  required ExerciseInfo? info,
  required int defaultRestSeconds,
}) => PlannedExercise(
  id: stored.id,
  exercise: info ?? _unknown(stored.exerciseSlug),
  restSeconds: stored.sets.firstOrNull?.targetRestSeconds ?? defaultRestSeconds,
  sets: List.unmodifiable(stored.sets.map(plannedEntryOf)),
);

// policy: allow-public-api used by the plan store.
WorkoutPlan planOf(
  StoredPlan stored, {
  required ExerciseInfo? Function(String slug) infoOf,
  required int defaultRestSeconds,
  DateTime? lastDone,
}) {
  final (:template, :exercises) = stored;
  return WorkoutPlan(
    id: template.id,
    name: template.name,
    style:
        CoverStyle.values.asNameMap()[template.coverStyle] ?? CoverStyle.mosaic,
    color:
        CoverColor.values.asNameMap()[template.coverColor] ?? CoverColor.orange,
    coverImage: template.coverImage,
    folderId: template.folderId,
    lastDone: lastDone,
    exercises: List.unmodifiable([
      for (final exercise in exercises)
        _plannedOf(
          exercise,
          info: infoOf(exercise.exerciseSlug),
          defaultRestSeconds: defaultRestSeconds,
        ),
    ]),
  );
}

bool _sameSet(SetEntry a, SetEntry b) =>
    a.reps == b.reps &&
    a.kg == b.kg &&
    a.seconds == b.seconds &&
    a.level == b.level;

/// Whether [planned] says nothing else than what is [stored].
bool _isUnchanged(
  PlannedExercise planned,
  WorkoutExercise stored,
  int defaultRestSeconds,
) {
  final before = _plannedOf(
    stored,
    info: planned.exercise,
    defaultRestSeconds: defaultRestSeconds,
  );
  return stored.exerciseSlug == planned.exercise.id &&
      before.restSeconds == planned.restSeconds &&
      before.sets.length == planned.sets.length &&
      before.sets.indexed.every((e) => _sameSet(e.$2, planned.sets[e.$1]));
}

/// An unchanged exercise keeps its stored sets, which can say more than the
/// plan does, such as a different rest after each.
WorkoutExercise _rowsOf(
  PlannedExercise planned, {
  required String templateId,
  required int orderIndex,
  required WorkoutExercise? stored,
  required int defaultRestSeconds,
}) {
  if (stored != null && _isUnchanged(planned, stored, defaultRestSeconds)) {
    return stored.copyWith(orderIndex: orderIndex);
  }
  final id = planned.id.isEmpty ? const Uuid().v4() : planned.id;
  return WorkoutExercise(
    id: id,
    workoutTemplateId: templateId,
    exerciseSlug: planned.exercise.id,
    notes: stored?.notes,
    orderIndex: orderIndex,
    sets: [
      for (final (index, entry) in planned.sets.indexed)
        _setRow(
          id,
          index,
          entry,
          isCardio: planned.exercise.kind == ExerciseKind.cardio,
          restSeconds: planned.restSeconds,
        ),
    ],
  );
}

WorkoutSet _setRow(
  String exerciseId,
  int index,
  SetEntry entry, {
  required bool isCardio,
  required int restSeconds,
}) {
  final target = setTargetOf(
    entry,
    isCardio: isCardio,
    restSeconds: restSeconds,
  );
  return WorkoutSet(
    workoutExerciseId: exerciseId,
    setIndex: index,
    targetReps: target.reps,
    targetWeight: target.weight,
    targetRestSeconds: target.restSeconds,
    targetDurationSeconds: target.durationSeconds,
    targetDifficulty: target.difficulty,
  );
}

/// What to write for [plan], on top of what is [stored] of it.
// policy: allow-public-api used by the plan store.
StoredPlan storedPlanOf(
  WorkoutPlan plan, {
  required StoredPlan? stored,
  required int defaultRestSeconds,
}) {
  final before = {
    for (final exercise in stored?.exercises ?? const <WorkoutExercise>[])
      exercise.id: exercise,
  };
  final name = plan.name.trim();
  return (
    template: WorkoutTemplate(
      id: plan.id,
      name: name.isEmpty ? unnamedWorkout : name,
      folderId: plan.folderId,
      coverStyle: plan.style.name,
      coverColor: plan.color.name,
      coverImage: plan.coverImage,
    ),
    exercises: [
      for (final (index, planned) in plan.exercises.indexed)
        _rowsOf(
          planned,
          templateId: plan.id,
          orderIndex: index,
          stored: before[planned.id],
          defaultRestSeconds: defaultRestSeconds,
        ),
    ],
  );
}

/// How unsaved changes are stored. Exercises are stored by their id.
// policy: allow-public-api used by the plan store.
String draftContentOf(WorkoutPlan plan) => jsonEncode({
  'id': plan.id,
  'name': plan.name,
  'style': plan.style.name,
  'color': plan.color.name,
  'coverImage': plan.coverImage,
  'folderId': plan.folderId,
  'exercises': [
    for (final planned in plan.exercises)
      {
        'id': planned.id,
        'exerciseId': planned.exercise.id,
        'restSeconds': planned.restSeconds,
        'sets': [
          for (final set in planned.sets)
            [set.reps, set.kg, set.seconds, set.level],
        ],
      },
  ],
});

/// The plan of [draftContentOf]. Throws if [content] cannot be read.
// policy: allow-public-api used by the plan store.
WorkoutPlan draftPlanOf(
  String content, {
  required ExerciseInfo? Function(String slug) infoOf,
}) {
  final map = jsonDecode(content) as Map<String, dynamic>;
  return WorkoutPlan(
    id: map['id'] as String,
    name: map['name'] as String,
    style: CoverStyle.values.byName(map['style'] as String),
    color: CoverColor.values.byName(map['color'] as String),
    coverImage: map['coverImage'] as String?,
    folderId: map['folderId'] as String?,
    exercises: List.unmodifiable([
      for (final exercise in map['exercises'] as List)
        PlannedExercise(
          id: exercise['id'] as String,
          exercise:
              infoOf(exercise['exerciseId'] as String) ??
              _unknown(exercise['exerciseId'] as String),
          restSeconds: exercise['restSeconds'] as int,
          sets: List.unmodifiable([
            for (final set in exercise['sets'] as List)
              SetEntry(
                reps: set[0] as int,
                kg: (set[1] as num).toDouble(),
                seconds: set[2] as int,
                level: set[3] as int,
              ),
          ]),
        ),
    ]),
  );
}
