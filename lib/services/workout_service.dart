import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';
import '../models/workout.dart';
import '../models/workout_exercise.dart';
import '../utils/calendar_days.dart';
import 'dao/workout_achievement_dao.dart';
import 'dao/workout_dao.dart';
import 'dao/workout_exercise_dao.dart';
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
  WorkoutAchievementService _workoutAchievementService =
      WorkoutAchievementService.instance;

  // Allow for mock injection in tests
  set workoutDao(WorkoutDao dao) => _workoutDao = dao;
  set workoutAchievementDao(WorkoutAchievementDao dao) =>
      _workoutAchievementDao = dao;
  set workoutExerciseDao(WorkoutExerciseDao dao) => _workoutExerciseDao = dao;
  set workoutAchievementService(WorkoutAchievementService service) =>
      _workoutAchievementService = service;

  List<Workout> _workouts = [];

  List<Workout> get workouts => _workouts;

  /// Loads the whole history. If that fails, the last loaded one stays.
  Future<void> loadData() async {
    _logger.info('Loading all workout data');
    try {
      _workouts = await _readWorkouts();
      _logger.info('Loaded ${_workouts.length} workouts');
    } catch (e, stackTrace) {
      _logger.severe('Failed to load workout data', e, stackTrace);
    }
    notifyListeners();
  }

  Future<List<Workout>> _readWorkouts() async {
    final workouts = await _workoutDao.getAllWorkouts();
    final workoutIds = [for (final workout in workouts) workout.id];
    final exercises = await _workoutExerciseDao.getWithSetsByWorkoutIds(
      workoutIds,
    );
    final achievements = await _workoutAchievementDao
        .getAchievementsByWorkoutIds(workoutIds);

    final exercisesByWorkoutId = <String, List<WorkoutExercise>>{};
    for (final exercise in exercises) {
      exercisesByWorkoutId
          .putIfAbsent(exercise.workoutId!, () => [])
          .add(exercise);
    }
    return [
      for (final workout in workouts)
        workout.copyWith(
          exercises: exercisesByWorkoutId[workout.id] ?? const [],
          achievements: achievements[workout.id] ?? const [],
        ),
    ];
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

  /// Workouts completed on the calendar day of [date], newest first.
  Future<List<Workout>> getWorkoutsForDate(DateTime date) async {
    final day = date.dateOnly;
    final workouts = await _completedWorkouts();
    return workouts.where((w) => w.startedAt!.dateOnly == day).toList();
  }

  /// Days with at least one completed workout, oldest first.
  Future<List<DateTime>> getDatesWithWorkouts() async {
    final workouts = await _completedWorkouts();
    final days = {for (final workout in workouts) workout.startedAt!.dateOnly};
    return days.toList()..sort();
  }

  Future<Iterable<Workout>> _completedWorkouts() async {
    final workouts = await getWorkoutsSortedByStartedAt();
    return workouts.where(
      (w) => w.status == WorkoutStatus.completed && w.startedAt != null,
    );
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
    await _workoutDao.deleteWorkout(workoutId);
    _workouts = _workouts.where((w) => w.id != workoutId).toList();
    await _clearInsightCaches();
    notifyListeners();
  }

  Future<void> _clearInsightCaches() async {
    await InsightsService.instance.clearCache();
    await InsightFeedService.instance.invalidateCache();
  }

  Workout? getWorkoutById(String id) {
    for (final workout in _workouts) {
      if (workout.id == id) {
        return workout;
      }
    }
    return null;
  }

  Future<void> clearUserWorkouts() async {
    _logger.warning('Clearing all user workouts');
    await _workoutDao.deleteAllWorkouts();
    _workouts = [];
    await _clearInsightCaches();
    notifyListeners();
  }
}
