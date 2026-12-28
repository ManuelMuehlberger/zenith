import 'cover.dart';
import 'exercise.dart';
import 'history.dart';
import 'muscle.dart';
import 'plan.dart';
import 'session.dart';

/// Rule CV2. The only way from a workout to its cover.
extension PlanCover on WorkoutPlan {
  CoverSpec get cover => CoverSpec(
    style: style,
    color: color,
    image: coverImage,
    exercises: [for (final e in exercises) ?_shape(e.exercise, e.sets)],
  );
}

/// The sets as they were done, whatever the plan says today (CV5).
extension PastCover on PastWorkout {
  CoverSpec get cover => CoverSpec(
    style: style,
    color: color,
    image: coverImage,
    exercises: [for (final e in exercises) ?_shape(e.exercise, e.sets)],
  );
}

/// All sets, logged or not. `visibleSets` of the picture shows the progress.
extension RunningCover on RunningWorkout {
  CoverSpec get cover => CoverSpec(
    style: style,
    color: color,
    image: coverImage,
    exercises: [
      for (final e in exercises)
        ?_shape(e.exercise, [for (final s in e.sets) s.logged ?? s.planned]),
    ],
  );
}

/// The family whose shape an exercise gets. Without a muscle it is core.
CoverFamily coverFamilyOf(ExerciseInfo exercise) =>
    exercise.kind == ExerciseKind.cardio
    ? CoverFamily.cardio
    : switch (exercise.main) {
        Muscle.chest => CoverFamily.chest,
        Muscle.back => CoverFamily.back,
        Muscle.shoulders => CoverFamily.shoulders,
        Muscle.biceps || Muscle.triceps || Muscle.forearms => CoverFamily.arms,
        Muscle.quads ||
        Muscle.hamstrings ||
        Muscle.glutes ||
        Muscle.calves => CoverFamily.legs,
        Muscle.core || null => CoverFamily.core,
      };

/// An exercise without sets has no part in the picture, and warm-ups are none
/// here. Timed sets count their seconds as reps.
CoverExercise? _shape(ExerciseInfo exercise, List<SetEntry> sets) {
  final counted = countedSets(sets);
  if (counted.isEmpty) return null;
  final first = shownSets(counted).first;
  return CoverExercise(
    family: coverFamilyOf(exercise),
    sets: counted.length,
    firstReps: first.reps > 0 ? first.reps : first.seconds,
  );
}
