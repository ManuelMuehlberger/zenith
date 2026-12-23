import 'package:sqflite/sqflite.dart';

import '../../models/typedefs.dart';
import '../../models/workout.dart';
import 'base_dao.dart';
import 'cover_assignment.dart';
import 'deleted_rows.dart';
import 'workout_exercise_dao.dart';

class WorkoutDao extends BaseDao<Workout> {
  WorkoutDao() : super('WorkoutDao');

  final WorkoutExerciseDao _exerciseDao = WorkoutExerciseDao();

  @override
  String get tableName => 'Workout';

  @override
  Workout fromMap(Map<String, dynamic> map) {
    return Workout.fromMap(map);
  }

  @override
  Map<String, dynamic> toMap(Workout workout) => workout.toMap();

  /// Inserts a workout. Without a cover it gets the one of its template.
  @override
  Future<int> insert(Workout model) async {
    final db = await database;
    return db.transaction((txn) async {
      final id = await txn.insert(tableName, toMap(model));
      await CoverAssignment.fillWorkouts(txn);
      return id;
    });
  }

  @override
  Future<void> upsert(DatabaseExecutor db, Map<String, dynamic> map) async {
    await super.upsert(db, map);
    await CoverAssignment.fillWorkouts(db);
  }

  /// Get workout by ID
  Future<Workout?> getWorkoutById(WorkoutId id) async {
    return await getById(id);
  }

  /// Get all workouts
  Future<List<Workout>> getAllWorkouts() async {
    return await getAll();
  }

  /// Get workouts by status
  Future<List<Workout>> getWorkoutsByStatus(WorkoutStatus status) async {
    final db = await database;
    logger.fine('Getting workouts with status: ${status.name}');
    try {
      final List<Map<String, dynamic>> maps = await db.query(
        tableName,
        where: 'status = ?',
        whereArgs: [status.index],
      );
      final workouts = maps.map((map) => fromMap(map)).toList();
      logger.fine(
        'Found ${workouts.length} workouts with status: ${status.name}',
      );
      return workouts;
    } catch (e) {
      logger.severe('Failed to get workouts with status ${status.name}: $e');
      rethrow;
    }
  }

  /// Get in-progress workouts (status = inProgress)
  Future<List<Workout>> getInProgressWorkouts() async {
    return await getWorkoutsByStatus(WorkoutStatus.inProgress);
  }

  /// Update workout
  Future<int> updateWorkout(Workout workout) async {
    return await update(workout);
  }

  /// Writes only mood and note. An empty note is stored as none.
  Future<void> saveMood(WorkoutId id, {int? mood, required String note}) async {
    final db = await database;
    final count = await db.update(
      tableName,
      {'mood': mood, 'notes': note.isEmpty ? null : note},
      where: 'id = ?',
      whereArgs: [id],
    );
    if (count == 0) {
      throw StateError('Workout not found: $id');
    }
  }

  /// Sets the end to [minutes] after the start. A workout without a start
  /// gets its end as start.
  Future<void> saveMinutes(WorkoutId id, int minutes) async {
    final db = await database;
    await db.transaction((txn) async {
      final rows = await txn.query(
        tableName,
        columns: ['startedAt', 'completedAt'],
        where: 'id = ?',
        whereArgs: [id],
      );
      final start = rows.isEmpty
          ? null
          : (rows.single['startedAt'] ?? rows.single['completedAt']) as String?;
      if (start == null) {
        throw StateError('Workout not found: $id');
      }
      final end = DateTime.parse(start).add(Duration(minutes: minutes));
      await txn.update(
        tableName,
        {'startedAt': start, 'completedAt': end.toIso8601String()},
        where: 'id = ?',
        whereArgs: [id],
      );
    });
  }

  /// Deletes a workout like [deleteWorkout] and returns how to put it back.
  Future<Future<void> Function()> deleteWithUndo(WorkoutId id) async {
    final db = await database;
    final rows = await db.transaction(
      (txn) => DeletedRows.take(txn, [
        (
          table: 'WorkoutSet',
          where:
              'workoutExerciseId IN '
              '(SELECT id FROM WorkoutExercise WHERE workoutId = ?)',
          args: [id],
        ),
        (table: 'WorkoutExercise', where: 'workoutId = ?', args: [id]),
        (table: 'WorkoutAchievement', where: 'workoutId = ?', args: [id]),
        (table: tableName, where: 'id = ?', args: [id]),
      ]),
    );
    return rows.restore;
  }

  /// Writes a workout with all its exercises and sets in one transaction,
  /// replacing what was stored for it.
  Future<void> saveWithExercises(Workout workout) async {
    final db = await database;
    await db.transaction((txn) async {
      await upsert(txn, toMap(workout));
      await _exerciseDao.replaceChildren(
        txn,
        'workoutId',
        workout.id,
        workout.exercises,
      );
    });
  }

  /// Deletes a workout with its exercises, sets and achievements.
  Future<void> deleteWorkout(WorkoutId id) async {
    final db = await database;
    await db.transaction((txn) async {
      final batch = txn.batch();
      _exerciseDao.addChildDeletes(batch, 'workoutId', id);
      batch.delete(
        'WorkoutAchievement',
        where: 'workoutId = ?',
        whereArgs: [id],
      );
      batch.delete(tableName, where: 'id = ?', whereArgs: [id]);
      await batch.commit(noResult: true);
    });
    logger.fine('Deleted workout $id');
  }

  /// Deletes every workout with its exercises, sets and achievements.
  /// Templates and their exercises stay.
  Future<void> deleteAllWorkouts() async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.rawDelete(
        'DELETE FROM WorkoutSet WHERE workoutExerciseId IN '
        '(SELECT id FROM WorkoutExercise WHERE workoutId IS NOT NULL)',
      );
      await txn.delete('WorkoutExercise', where: 'workoutId IS NOT NULL');
      await txn.delete('WorkoutAchievement');
      await txn.delete(tableName);
    });
  }
}
