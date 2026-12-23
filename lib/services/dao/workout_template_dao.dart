import '../../models/typedefs.dart';
import '../../models/workout_template.dart';
import 'base_dao.dart';
import 'cover_assignment.dart';
import 'workout_exercise_dao.dart';

class WorkoutTemplateDao extends BaseDao<WorkoutTemplate> {
  WorkoutTemplateDao() : super('WorkoutTemplateDao');

  final WorkoutExerciseDao _exerciseDao = WorkoutExerciseDao();

  @override
  String get tableName => 'WorkoutTemplate';

  @override
  WorkoutTemplate fromMap(Map<String, dynamic> map) =>
      WorkoutTemplate.fromMap(map);

  @override
  Map<String, dynamic> toMap(WorkoutTemplate workoutTemplate) =>
      workoutTemplate.toMap();

  /// Inserts a template. Without a cover it gets the next one.
  @override
  Future<int> insert(WorkoutTemplate model) async {
    final db = await database;
    return db.transaction((txn) async {
      final id = await txn.insert(tableName, toMap(model));
      await CoverAssignment.fillTemplates(txn);
      return id;
    });
  }

  /// Get workout template by ID
  Future<WorkoutTemplate?> getWorkoutTemplateById(WorkoutTemplateId id) async {
    return await getById(id);
  }

  /// Get all workout templates in a specific folder ordered by orderIndex
  Future<List<WorkoutTemplate>> getWorkoutTemplatesByFolderId(
    WorkoutFolderId folderId,
  ) async {
    final db = await database;
    logger.fine('Getting workout templates for folder: $folderId');
    try {
      final List<Map<String, dynamic>> maps = await db.query(
        tableName,
        where: 'folderId = ?',
        whereArgs: [folderId],
        orderBy: 'orderIndex ASC',
      );
      final templates = maps.map((map) => fromMap(map)).toList();
      logger.fine(
        'Found ${templates.length} workout templates in folder $folderId',
      );
      return templates;
    } catch (e) {
      logger.severe('Failed to get workout templates for folder $folderId: $e');
      rethrow;
    }
  }

  /// Get all workout templates without a folder (orphaned templates)
  Future<List<WorkoutTemplate>> getWorkoutTemplatesWithoutFolder() async {
    final db = await database;
    logger.fine('Getting workout templates without folder');
    try {
      final List<Map<String, dynamic>> maps = await db.query(
        tableName,
        where: 'folderId IS NULL',
        orderBy: 'orderIndex ASC',
      );
      final templates = maps.map((map) => fromMap(map)).toList();
      logger.fine('Found ${templates.length} workout templates without folder');
      return templates;
    } catch (e) {
      logger.severe('Failed to get workout templates without folder: $e');
      rethrow;
    }
  }

  /// Get all workout templates ordered by folder and orderIndex
  Future<List<WorkoutTemplate>> getAllWorkoutTemplatesOrdered() async {
    final db = await database;
    logger.fine('Getting all workout templates ordered');
    try {
      final List<Map<String, dynamic>> maps = await db.query(
        tableName,
        orderBy: 'folderId ASC, orderIndex ASC',
      );
      final templates = maps.map((map) => fromMap(map)).toList();
      logger.fine('Found ${templates.length} workout templates');
      return templates;
    } catch (e) {
      logger.severe('Failed to get all workout templates: $e');
      rethrow;
    }
  }

  /// Update workout template
  Future<int> updateWorkoutTemplate(WorkoutTemplate workoutTemplate) async {
    return await update(workoutTemplate);
  }

  /// Deletes a template with its exercises and sets.
  Future<int> deleteWorkoutTemplate(WorkoutTemplateId id) async {
    final db = await database;
    return db.transaction((txn) async {
      final batch = txn.batch();
      _exerciseDao.addChildDeletes(batch, 'workoutTemplateId', id);
      await batch.commit(noResult: true);
      return txn.delete(tableName, where: 'id = ?', whereArgs: [id]);
    });
  }
}
