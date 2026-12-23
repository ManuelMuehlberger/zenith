import 'package:sqflite/sqflite.dart';

import '../../models/typedefs.dart';
import '../../models/workout_exercise.dart';
import '../../models/workout_set.dart';
import 'base_dao.dart';
import 'workout_set_dao.dart';

class WorkoutExerciseDao extends BaseDao<WorkoutExercise> {
  WorkoutExerciseDao() : super('WorkoutExerciseDao');

  final WorkoutSetDao _setDao = WorkoutSetDao();

  @override
  String get tableName => 'WorkoutExercise';

  @override
  WorkoutExercise fromMap(Map<String, dynamic> map) {
    return WorkoutExercise.fromMap(map);
  }

  @override
  Map<String, dynamic> toMap(WorkoutExercise workoutExercise) {
    return {
      'id': workoutExercise.id,
      'workoutTemplateId': workoutExercise.workoutTemplateId,
      'workoutId': workoutExercise.workoutId,
      'exerciseSlug': workoutExercise.exerciseSlug,
      'notes': workoutExercise.notes,
      'orderIndex': workoutExercise.orderIndex,
    };
  }

  /// The exercises of a workout with their sets.
  Future<List<WorkoutExercise>> getWithSetsByWorkoutIds(
    List<WorkoutId> workoutIds,
  ) => _withSets(getWhereIn('workoutId', workoutIds, orderBy: 'orderIndex'));

  /// The exercises of a template with their sets.
  Future<List<WorkoutExercise>> getWithSetsByTemplateId(
    WorkoutTemplateId templateId,
  ) => _withSets(
    getWhereIn('workoutTemplateId', [templateId], orderBy: 'orderIndex'),
  );

  /// The exercises of several templates with their sets.
  Future<List<WorkoutExercise>> getWithSetsByTemplateIds(
    List<WorkoutTemplateId> templateIds,
  ) => _withSets(
    getWhereIn('workoutTemplateId', templateIds, orderBy: 'orderIndex'),
  );

  /// Replaces the sets of one exercise of a workout with what [change] makes of
  /// them, in one transaction. Without any set the exercise is removed too.
  Future<void> changeSets(
    WorkoutId workoutId,
    WorkoutExerciseId exerciseId,
    List<WorkoutSet> Function(List<WorkoutSet> stored) change,
  ) async {
    final db = await database;
    await db.transaction((txn) async {
      final owner = await txn.query(
        tableName,
        where: 'id = ? AND workoutId = ?',
        whereArgs: [exerciseId, workoutId],
      );
      if (owner.isEmpty) {
        throw StateError('The exercise is not in this workout.');
      }
      final rows = await txn.query(
        _setDao.tableName,
        where: 'workoutExerciseId = ?',
        whereArgs: [exerciseId],
        orderBy: 'setIndex, rowid',
      );
      final sets = change([for (final row in rows) _setDao.fromMap(row)]);
      final kept = {for (final set in sets) set.id};
      for (final row in rows) {
        if (kept.contains(row['id'])) continue;
        await txn.delete(
          _setDao.tableName,
          where: 'id = ?',
          whereArgs: [row['id']],
        );
      }
      for (final (index, set) in sets.indexed) {
        await _setDao.upsert(txn, _setDao.toMap(set.copyWith(setIndex: index)));
      }
      if (sets.isEmpty) {
        await txn.delete(tableName, where: 'id = ?', whereArgs: [exerciseId]);
      }
    });
  }

  Future<List<WorkoutExercise>> _withSets(
    Future<List<WorkoutExercise>> query,
  ) async {
    final exercises = await query;
    final sets = await _setDao.getWorkoutSetsByWorkoutExerciseIds([
      for (final exercise in exercises) exercise.id,
    ]);
    final setsByExercise = <WorkoutExerciseId, List<WorkoutSet>>{};
    for (final set in sets) {
      setsByExercise.putIfAbsent(set.workoutExerciseId, () => []).add(set);
    }
    return [
      for (final exercise in exercises)
        exercise.copyWith(sets: setsByExercise[exercise.id] ?? const []),
    ];
  }

  /// Replaces everything stored for a template in one transaction.
  Future<void> replaceForTemplate(
    WorkoutTemplateId templateId,
    List<WorkoutExercise> exercises,
  ) async {
    final db = await database;
    await db.transaction(
      (txn) => replaceChildren(txn, 'workoutTemplateId', templateId, exercises),
    );
  }

  /// Replaces the exercises and sets whose [ownerColumn] is [ownerId].
  Future<void> replaceChildren(
    Transaction txn,
    String ownerColumn,
    String ownerId,
    List<WorkoutExercise> exercises,
  ) async {
    final batch = txn.batch();
    addChildDeletes(batch, ownerColumn, ownerId);
    for (final exercise in exercises) {
      batch.insert(tableName, toMap(exercise));
      for (final set in exercise.sets) {
        batch.insert(_setDao.tableName, _setDao.toMap(set));
      }
    }
    await batch.commit(noResult: true);
  }

  /// Foreign keys are not enforced, so sets have to be deleted explicitly.
  void addChildDeletes(Batch batch, String ownerColumn, String ownerId) {
    batch.delete(
      _setDao.tableName,
      where:
          'workoutExerciseId IN '
          '(SELECT id FROM $tableName WHERE $ownerColumn = ?)',
      whereArgs: [ownerId],
    );
    batch.delete(tableName, where: '$ownerColumn = ?', whereArgs: [ownerId]);
  }

  /// Get exercise frequency count from completed workouts
  Future<Map<String, int>> getExerciseFrequency() async {
    final db = await database;
    logger.fine('Getting exercise frequency');
    try {
      final List<Map<String, dynamic>> results = await db.rawQuery('''
        SELECT we.exerciseSlug, COUNT(*) as count
        FROM WorkoutExercise we
        JOIN Workout w ON we.workoutId = w.id
        WHERE w.status = 2
        GROUP BY we.exerciseSlug
      ''');

      final Map<String, int> frequencyMap = {};
      for (final row in results) {
        frequencyMap[row['exerciseSlug'] as String] = row['count'] as int;
      }

      logger.fine('Calculated frequency for ${frequencyMap.length} exercises');
      return frequencyMap;
    } catch (e) {
      logger.severe('Failed to get exercise frequency: $e');
      return {};
    }
  }
}
