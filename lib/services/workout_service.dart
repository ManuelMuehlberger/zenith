import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';
import '../models/workout.dart';
import '../models/workout_exercise.dart';
import '../models/workout_set.dart';
import 'dao/workout_achievement_dao.dart';
import 'dao/workout_dao.dart';
import 'dao/workout_exercise_dao.dart';

class WorkoutService extends ChangeNotifier {
  static final WorkoutService _instance = WorkoutService._internal();
  final Logger _logger = Logger('WorkoutService');

  factory WorkoutService() => _instance;
  WorkoutService._internal();

  static WorkoutService get instance => _instance;

  final WorkoutDao _workoutDao = WorkoutDao();
  final WorkoutAchievementDao _workoutAchievementDao = WorkoutAchievementDao();
  final WorkoutExerciseDao _workoutExerciseDao = WorkoutExerciseDao();

  List<Workout> _workouts = [];

  List<Workout> get workouts => _workouts;

  /// Loads the whole history. If that fails, the last loaded one stays.
  Future<void> loadData() async {
    _logger.info('Loading all workout data');
    try {
      await reload();
    } catch (e, stackTrace) {
      _logger.severe('Failed to load workout data', e, stackTrace);
      notifyListeners();
    }
  }

  /// Like [loadData], but throws if the history cannot be read.
  Future<void> reload() async {
    _workouts = await _readWorkouts();
    _logger.info('Loaded ${_workouts.length} workouts');
    notifyListeners();
  }

  /// Replaces the sets of one exercise of a stored workout.
  Future<void> changeSets(
    String workoutId,
    String workoutExerciseId,
    List<WorkoutSet> Function(List<WorkoutSet> stored) change,
  ) async {
    await _workoutExerciseDao.changeSets(workoutId, workoutExerciseId, change);
    await loadData();
  }

  Future<void> saveMood(
    String workoutId, {
    int? mood,
    required String note,
  }) async {
    await _workoutDao.saveMood(workoutId, mood: mood, note: note);
    await loadData();
  }

  Future<void> saveMinutes(String workoutId, int minutes) async {
    await _workoutDao.saveMinutes(workoutId, minutes);
    await loadData();
  }

  /// Deletes a workout and returns how to take that back.
  Future<Future<void> Function()> deleteWithUndo(String workoutId) async {
    final restore = await _workoutDao.deleteWithUndo(workoutId);
    await loadData();
    return () async {
      await restore();
      await loadData();
    };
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
}
