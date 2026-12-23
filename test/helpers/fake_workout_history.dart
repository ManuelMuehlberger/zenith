import 'package:zenith/models/workout.dart';
import 'package:zenith/models/workout_achievement.dart';
import 'package:zenith/models/workout_exercise.dart';
import 'package:zenith/services/dao/workout_achievement_dao.dart';
import 'package:zenith/services/dao/workout_dao.dart';
import 'package:zenith/services/dao/workout_exercise_dao.dart';
import 'package:zenith/services/workout_service.dart';

/// The stored history for widget tests, where file access never completes.
/// Tests of services use the real database instead.
class FakeWorkoutHistory {
  /// Makes [WorkoutService] read from here.
  FakeWorkoutHistory.install([this.workouts = const []]) {
    WorkoutService.instance
      ..workoutDao = _WorkoutDao(this)
      ..workoutExerciseDao = _WorkoutExerciseDao(this)
      ..workoutAchievementDao = _WorkoutAchievementDao(this);
  }

  List<Workout> workouts;

  /// How often the history was read.
  int reads = 0;
}

class _WorkoutDao extends WorkoutDao {
  _WorkoutDao(this._history);

  final FakeWorkoutHistory _history;

  @override
  Future<List<Workout>> getAllWorkouts() async {
    _history.reads++;
    return _history.workouts;
  }

  @override
  Future<void> deleteWorkout(String id) async {
    _history.workouts = [
      for (final workout in _history.workouts)
        if (workout.id != id) workout,
    ];
  }
}

class _WorkoutExerciseDao extends WorkoutExerciseDao {
  _WorkoutExerciseDao(this._history);

  final FakeWorkoutHistory _history;

  @override
  Future<List<WorkoutExercise>> getWithSetsByWorkoutIds(
    List<String> workoutIds,
  ) async => [
    for (final workout in _history.workouts)
      if (workoutIds.contains(workout.id)) ...workout.exercises,
  ];
}

class _WorkoutAchievementDao extends WorkoutAchievementDao {
  _WorkoutAchievementDao(this._history);

  final FakeWorkoutHistory _history;

  @override
  Future<Map<String, List<WorkoutAchievement>>> getAchievementsByWorkoutIds(
    List<String> workoutIds,
  ) async => {
    for (final workout in _history.workouts)
      if (workout.achievements.isNotEmpty) workout.id: workout.achievements,
  };
}
