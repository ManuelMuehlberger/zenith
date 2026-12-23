import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';
import '../models/workout.dart';
import '../models/workout_exercise.dart';
import '../models/workout_set.dart';
import 'dao/workout_achievement_dao.dart';
import 'dao/workout_dao.dart';
import 'dao/workout_exercise_dao.dart';
import 'dao/workout_set_dao.dart';
import 'insights/insight_feed_service.dart';
import 'insights_service.dart';
import 'workout_achievement_service.dart';

class WorkoutService extends ChangeNotifier {
  static final WorkoutService _instance = WorkoutService._internal();
  final Logger _logger = Logger('WorkoutService');

  factory WorkoutService() => _instance;
  WorkoutService._internal();

  static WorkoutService get instance => _instance;

  // Inject DAOs
  WorkoutDao _workoutDao = WorkoutDao();
  WorkoutAchievementDao _workoutAchievementDao = WorkoutAchievementDao();
  WorkoutExerciseDao _workoutExerciseDao = WorkoutExerciseDao();
  WorkoutSetDao _workoutSetDao = WorkoutSetDao();
  WorkoutAchievementService _workoutAchievementService =
      WorkoutAchievementService.instance;

  // Allow for mock injection in tests
  set workoutDao(WorkoutDao dao) => _workoutDao = dao;
  set workoutAchievementDao(WorkoutAchievementDao dao) =>
      _workoutAchievementDao = dao;
  set workoutExerciseDao(WorkoutExerciseDao dao) => _workoutExerciseDao = dao;
  set workoutSetDao(WorkoutSetDao dao) => _workoutSetDao = dao;
  set workoutAchievementService(WorkoutAchievementService service) =>
      _workoutAchievementService = service;

  List<Workout> _workouts = [];

  List<Workout> get workouts => _workouts;

  Future<void> loadData() async {
    _logger.info('Loading all workout data');
    try {
      _workouts = await _workoutDao.getAllWorkouts();
      _logger.fine('Loaded ${_workouts.length} workouts');

      if (_workouts.isEmpty) {
        _logger.info('No workouts found to load');
        return;
      }

      final workoutIds = _workouts
          .map((workout) => workout.id)
          .toList(growable: false);
      final workoutExercises = await _workoutExerciseDao
          .getWorkoutExercisesByWorkoutIds(workoutIds);
      final exerciseIds = workoutExercises
          .map((exercise) => exercise.id)
          .toList(growable: false);
      final workoutSets = await _workoutSetDao
          .getWorkoutSetsByWorkoutExerciseIds(exerciseIds);
      final achievementsByWorkoutId = await _workoutAchievementDao
          .getAchievementsByWorkoutIds(workoutIds);

      final setsByExerciseId = <String, List<WorkoutSet>>{};
      for (final workoutSet in workoutSets) {
        setsByExerciseId
            .putIfAbsent(workoutSet.workoutExerciseId, () => [])
            .add(workoutSet);
      }

      final exercisesByWorkoutId = <String, List<WorkoutExercise>>{};
      for (final workoutExercise in workoutExercises) {
        final workoutId = workoutExercise.workoutId;
        if (workoutId == null) {
          continue;
        }

        final exerciseWithSets = workoutExercise.copyWith(
          sets: setsByExerciseId[workoutExercise.id] ?? const <WorkoutSet>[],
        );
        exercisesByWorkoutId
            .putIfAbsent(workoutId, () => [])
            .add(exerciseWithSets);
      }

      _workouts = _workouts
          .map(
            (workout) => workout.copyWith(
              exercises:
                  exercisesByWorkoutId[workout.id] ?? const <WorkoutExercise>[],
              achievements: achievementsByWorkoutId[workout.id] ?? const [],
            ),
          )
          .toList();

      _logger.info('Finished loading exercises and sets for all workouts');
    } catch (e) {
      _logger.severe('Failed to load workout data: $e');
      _workouts = [];
    } finally {
      notifyListeners();
    }
  }

  Future<List<Workout>> getWorkoutsSortedByStartedAt() async {
    _logger.fine('Getting workouts sorted by startedAt descending');
    await loadData();

    final workouts = List<Workout>.from(_workouts)
      ..sort(
        (a, b) => (b.startedAt ?? DateTime.fromMillisecondsSinceEpoch(0))
            .compareTo(a.startedAt ?? DateTime.fromMillisecondsSinceEpoch(0)),
      );

    return workouts;
  }

  Future<List<Workout>> getWorkoutsForDate(DateTime date) async {
    _logger.fine('Getting workouts for date: ${date.toIso8601String()}');
    final allWorkouts = await getWorkoutsSortedByStartedAt();
    final targetDate = DateTime(date.year, date.month, date.day);

    return allWorkouts.where((workout) {
      final startedAt = workout.startedAt;
      if (startedAt == null) {
        return false;
      }

      final workoutDate = DateTime(
        startedAt.year,
        startedAt.month,
        startedAt.day,
      );
      return workoutDate == targetDate;
    }).toList();
  }

  Future<List<DateTime>> getDatesWithWorkouts() async {
    _logger.fine('Getting dates with workouts');
    final workouts = await getWorkoutsSortedByStartedAt();
    final dates = <DateTime>{};

    for (final workout in workouts) {
      final startedAt = workout.startedAt;
      if (startedAt != null) {
        dates.add(DateTime(startedAt.year, startedAt.month, startedAt.day));
      }
    }

    return dates.toList()..sort();
  }

  Future<int> rebuildAchievementsForCompletedWorkouts() async {
    _logger.info('Rebuilding achievements for completed workout history');

    await loadData();

    final completedWorkouts = List<Workout>.from(_workouts)
      ..sort((a, b) {
        final aTimestamp =
            a.completedAt ??
            a.startedAt ??
            DateTime.fromMillisecondsSinceEpoch(0);
        final bTimestamp =
            b.completedAt ??
            b.startedAt ??
            DateTime.fromMillisecondsSinceEpoch(0);
        return aTimestamp.compareTo(bTimestamp);
      });

    final priorCompletedHistory = <Workout>[];
    var rebuiltCount = 0;

    for (final workout in completedWorkouts) {
      if (workout.status != WorkoutStatus.completed) {
        continue;
      }

      final achievements = await _workoutAchievementService.evaluateForWorkout(
        workout,
        history: priorCompletedHistory,
        earnedAt: workout.completedAt,
      );
      await _workoutAchievementDao.replaceAchievementsForWorkout(
        workout.id,
        achievements,
      );
      priorCompletedHistory.add(workout.copyWith(achievements: achievements));
      rebuiltCount++;
    }

    await loadData();
    _logger.info('Rebuilt achievements for $rebuiltCount completed workouts');
    return rebuiltCount;
  }

  Future<void> deleteWorkout(String workoutId) async {
    _logger.info('Deleting workout with id: $workoutId');
    final workoutExercises = await _workoutExerciseDao
        .getWorkoutExercisesByWorkoutId(workoutId);
    for (final exercise in workoutExercises) {
      await _workoutSetDao.deleteWorkoutSetsByWorkoutExerciseId(exercise.id);
    }
    await _workoutExerciseDao.deleteWorkoutExercisesByWorkoutId(workoutId);
    _logger.fine('Deleted associated exercises and sets');
    await _workoutAchievementDao.deleteAchievementsByWorkoutId(workoutId);
    _logger.fine('Deleted associated achievements');

    await _workoutDao.deleteWorkout(workoutId);
    _workouts.removeWhere((w) => w.id == workoutId);
    _logger.fine('Workout deleted from database and cache');
    await _clearInsightCaches();
    notifyListeners();
  }

  Future<void> reorderExercisesInWorkout(
    String workoutId,
    int oldIndex,
    int newIndex,
  ) async {
    _logger.info(
      'Reordering exercises in workout $workoutId from $oldIndex to $newIndex',
    );
    final workoutIndex = _workouts.indexWhere((w) => w.id == workoutId);
    if (workoutIndex == -1) {
      _logger.warning('Workout with id $workoutId not found');
      return;
    }

    final workout = _workouts[workoutIndex];
    if (oldIndex < 0 ||
        oldIndex >= workout.exercises.length ||
        newIndex < 0 ||
        newIndex >= workout.exercises.length) {
      _logger.warning('Invalid reorder indices for exercises');
      return;
    }

    // Create a copy of the exercises list
    final exercises = List<WorkoutExercise>.from(workout.exercises);

    // Remove the exercise from the old position
    final exercise = exercises.removeAt(oldIndex);
    // Insert it at the new position
    exercises.insert(newIndex, exercise);

    // Update orderIndex for all exercises in the workout
    for (int i = 0; i < exercises.length; i++) {
      final updatedExercise = exercises[i].copyWith(orderIndex: i);
      await _workoutExerciseDao.updateWorkoutExercise(updatedExercise);
      exercises[i] = updatedExercise;
    }

    // Update the workout with reordered exercises
    final updatedWorkout = workout.copyWith(exercises: exercises);
    await _workoutDao.updateWorkout(updatedWorkout);
    _workouts[workoutIndex] = updatedWorkout;
    notifyListeners();
  }

  Future<void> _clearInsightCaches() async {
    await InsightsService.instance.clearCache();
    await InsightFeedService.instance.invalidateCache();
  }

  // Helper methods
  List<Workout> getWorkoutsInFolder(String? folderId) {
    final workouts = _workouts.where((w) => w.folderId == folderId).toList();
    workouts.sort((a, b) => (a.orderIndex ?? 0).compareTo(b.orderIndex ?? 0));
    return workouts;
  }

  Workout? getWorkoutById(String id) {
    try {
      return _workouts.firstWhere((w) => w.id == id);
    } catch (e) {
      return null;
    }
  }

  Future<void> clearUserWorkouts() async {
    _logger.warning('Clearing all user workouts');
    for (final workout in _workouts) {
      for (final exercise in workout.exercises) {
        await _workoutSetDao.deleteWorkoutSetsByWorkoutExerciseId(exercise.id);
      }
      await _workoutExerciseDao.deleteWorkoutExercisesByWorkoutId(workout.id);
      await _workoutDao.deleteWorkout(workout.id);
    }

    _workouts = [];
    _logger.info('All user workouts cleared');
    await _clearInsightCaches();
    notifyListeners();
  }
}
