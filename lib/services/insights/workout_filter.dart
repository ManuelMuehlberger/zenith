import '../../models/exercise.dart';
import '../../models/workout.dart';
import '../../models/workout_exercise.dart';
import '../../models/workout_set.dart';
import '../exercise_service.dart';

/// The filters of the insights page, and the totals of what passes them.
/// Only completed sets count, as in the totals of a single workout.
// policy: allow-public-api shared by the workout insight providers.
class WorkoutFilter {
  WorkoutFilter(Map<String, dynamic> filters)
    : _workoutName = filters['workoutName'] as String?,
      _muscleGroup = filters['muscleGroup'] as String?,
      _equipment = filters['equipment'] as String?,
      _isBodyWeight = filters['isBodyWeight'] as bool?;

  final String? _workoutName;
  final String? _muscleGroup;
  final String? _equipment;
  final bool? _isBodyWeight;

  late final Map<String, Exercise> _catalog = {
    for (final exercise in ExerciseService.instance.allExercises)
      exercise.slug: exercise,
  };

  bool get _filtersExercises =>
      _muscleGroup != null || _equipment != null || _isBodyWeight != null;

  /// Completed workouts that pass the filters and started before [now].
  List<Workout> apply(Iterable<Workout> workouts, DateTime now) => [
    for (final workout in completed(workouts))
      if (!workout.startedAt!.isAfter(now) && _matchesWorkout(workout)) workout,
  ];

  static Iterable<Workout> completed(Iterable<Workout> workouts) => workouts
      .where((w) => w.status == WorkoutStatus.completed && w.startedAt != null);

  double volumeOf(Workout workout) => _setsOf(workout).fold(
    0,
    (sum, set) => sum + (set.actualWeight ?? 0) * (set.actualReps ?? 0),
  );

  int setCountOf(Workout workout) => _setsOf(workout).length;

  Iterable<WorkoutSet> _setsOf(Workout workout) => workout.exercises
      .where(_matchesExercise)
      .expand((exercise) => exercise.sets)
      .where((set) => set.isCompleted);

  bool _matchesWorkout(Workout workout) =>
      (_workoutName == null || workout.name == _workoutName) &&
      (!_filtersExercises || workout.exercises.any(_matchesExercise));

  bool _matchesExercise(WorkoutExercise exercise) {
    if (!_filtersExercises) {
      return true;
    }
    final detail = _catalog[exercise.exerciseSlug];
    return detail != null &&
        (_muscleGroup == null ||
            detail.primaryMuscleGroup.name == _muscleGroup) &&
        (_equipment == null || detail.equipment == _equipment) &&
        (_isBodyWeight == null || detail.isBodyWeightExercise == _isBodyWeight);
  }
}

// policy: allow-public-api shared by the workout insight providers.
extension WorkoutDuration on Workout {
  /// Whole minutes from start to finish, or 0 if one of them is unknown.
  int get durationMinutes {
    final start = startedAt;
    final end = completedAt;
    return start == null || end == null || end.isBefore(start)
        ? 0
        : end.difference(start).inMinutes;
  }
}
