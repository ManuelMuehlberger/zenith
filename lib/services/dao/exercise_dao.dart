import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../../models/exercise.dart';
import 'base_dao.dart';
import 'gym_dao.dart';

class ExerciseDao extends BaseDao<Exercise> {
  ExerciseDao() : super('ExerciseDao');

  static const _gym = GymDao();

  @override
  String get tableName => 'Exercise';

  /// Whether it takes plates is the gym's to say, not the row's: without
  /// [loadsPlates] it is as usual.
  @override
  Exercise fromMap(Map<String, dynamic> map, {bool? loadsPlates}) {
    return Exercise.fromMap({
      ...map,
      'loadsPlates':
          loadsPlates ??
          GymDao.usuallyTakesPlates(
            map['slug'] as String,
            isOwn: map['isCustom'] == 1,
          ),
    });
  }

  @override
  Map<String, dynamic> toMap(Exercise exercise) {
    return {
      'slug': exercise.slug,
      'name': exercise.name,
      'primaryMuscleGroup': exercise.primaryMuscleGroup.name,
      'secondaryMuscleGroups': jsonEncode(
        exercise.secondaryMuscleGroups.map((e) => e.name).toList(),
      ),
      'instructions': jsonEncode(exercise.instructions),
      'equipment': exercise.equipment,
      'image': exercise.image,
      'animation': exercise.animation,
      'muscleActivation': jsonEncode(
        exercise.muscleActivation.map(
          (key, value) => MapEntry(key.name, value),
        ),
      ),
      'exerciseIntensity': exercise.exerciseIntensity,
      'isBodyWeightExercise': exercise.isBodyWeightExercise ? 1 : 0,
      'isCustom': exercise.isCustom ? 1 : 0,
      'isArchived': exercise.isArchived ? 1 : 0,
      'type': exercise.type.storageValue,
      'logsLevel': exercise.logsLevel ? 1 : 0,
    };
  }

  /// Get all exercises
  Future<List<Exercise>> getAllExercises() async {
    final db = await database;
    final switches = await _gym.switches(db);
    return [
      for (final row in await db.query(tableName))
        fromMap(row, loadsPlates: switches[row['slug']]),
    ];
  }

  /// Get exercise by slug
  Future<Exercise?> getExerciseBySlug(String slug) async {
    final db = await database;
    logger.fine('Getting exercise by slug: $slug');
    try {
      final List<Map<String, dynamic>> maps = await db.query(
        tableName,
        where: 'slug = ?',
        whereArgs: [slug],
      );

      if (maps.isNotEmpty) {
        logger.fine('Found exercise with slug: $slug');
        final switches = await _gym.switches(db);
        return fromMap(maps.first, loadsPlates: switches[slug]);
      }
      logger.fine('Exercise with slug $slug not found');
      return null;
    } catch (e) {
      logger.severe('Failed to get exercise by slug $slug: $e');
      rethrow;
    }
  }

  Future<Exercise> createCustomExercise(Exercise exercise) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.insert(
        tableName,
        toMap(exercise),
        conflictAlgorithm: ConflictAlgorithm.abort,
      );
      await _setSwitch(txn, exercise);
    });
    return exercise;
  }

  Future<int> updateExercise(Exercise exercise) async {
    final db = await database;
    return db.transaction((txn) async {
      final count = await txn.update(
        tableName,
        toMap(exercise)..remove('slug'),
        where: 'slug = ?',
        whereArgs: [exercise.slug],
      );
      await _setSwitch(txn, exercise);
      return count;
    });
  }

  Future<void> _setSwitch(DatabaseExecutor db, Exercise exercise) =>
      _gym.setSwitch(db, exercise.slug, loadsPlates: exercise.loadsPlates);

  // policy: allow-public-api the switch of a machine, also a bundled one.
  Future<void> setLoadsPlates(String slug, bool value) async {
    final db = await database;
    await db.transaction(
      (txn) => _gym.setSwitch(txn, slug, loadsPlates: value),
    );
  }

  /// Brings a deleted exercise back to the list. See `PlanDao.archiveExercise`.
  // policy: allow-public-api how a deleted custom exercise comes back.
  Future<void> unarchiveBySlug(String slug) async {
    final db = await database;
    await db.update(
      tableName,
      {'isArchived': 0},
      where: 'slug = ?',
      whereArgs: [slug],
    );
  }
}
