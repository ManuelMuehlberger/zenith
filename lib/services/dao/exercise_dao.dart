import 'dart:convert';

import '../../models/exercise.dart';
import 'base_dao.dart';

class ExerciseDao extends BaseDao<Exercise> {
  ExerciseDao() : super('ExerciseDao');

  @override
  String get tableName => 'Exercise';

  @override
  Exercise fromMap(Map<String, dynamic> map) {
    return Exercise.fromMap(map);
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
      'loadsPlates': exercise.loadsPlates ? 1 : 0,
    };
  }

  /// Get all exercises
  Future<List<Exercise>> getAllExercises() async {
    return await getAll();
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
        return fromMap(maps.first);
      }
      logger.fine('Exercise with slug $slug not found');
      return null;
    } catch (e) {
      logger.severe('Failed to get exercise by slug $slug: $e');
      rethrow;
    }
  }

  Future<Exercise> createCustomExercise(Exercise exercise) async {
    await insert(exercise);
    return exercise;
  }

  Future<int> updateExercise(Exercise exercise) async {
    return await update(exercise, idColumn: 'slug');
  }

  // policy: allow-public-api the switch of a machine, also a bundled one.
  Future<void> setLoadsPlates(String slug, bool value) async {
    final db = await database;
    await db.update(
      tableName,
      {'loadsPlates': value ? 1 : 0},
      where: 'slug = ?',
      whereArgs: [slug],
    );
  }

  // policy: allow-public-api how a custom exercise is deleted.
  Future<void> archiveBySlug(String slug) => _setArchived(slug, 1);

  // policy: allow-public-api how deleting a custom exercise is undone.
  Future<void> unarchiveBySlug(String slug) => _setArchived(slug, 0);

  Future<void> _setArchived(String slug, int archived) async {
    final db = await database;
    await db.update(
      tableName,
      {'isArchived': archived},
      where: 'slug = ?',
      whereArgs: [slug],
    );
  }
}
