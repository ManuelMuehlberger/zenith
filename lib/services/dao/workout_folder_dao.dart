import '../../models/workout_folder.dart';
import 'base_dao.dart';

class WorkoutFolderDao extends BaseDao<WorkoutFolder> {
  WorkoutFolderDao() : super('WorkoutFolderDao');

  @override
  String get tableName => 'WorkoutFolder';

  @override
  WorkoutFolder fromMap(Map<String, dynamic> map) => WorkoutFolder.fromMap(map);

  @override
  Map<String, dynamic> toMap(WorkoutFolder workoutFolder) =>
      workoutFolder.toMap();

  /// Get all workout folders ordered by orderIndex
  Future<List<WorkoutFolder>> getAllWorkoutFoldersOrdered() async {
    final db = await database;
    logger.fine('Getting all workout folders ordered by orderIndex');
    try {
      final List<Map<String, dynamic>> maps = await db.query(
        tableName,
        orderBy: 'orderIndex ASC, name COLLATE NOCASE ASC',
      );
      final folders = maps.map((map) => fromMap(map)).toList();
      logger.fine('Found ${folders.length} workout folders');
      return folders;
    } catch (e) {
      logger.severe('Failed to get all workout folders: $e');
      rethrow;
    }
  }

  /// Update workout folder
  Future<int> updateWorkoutFolder(WorkoutFolder workoutFolder) async {
    return await update(workoutFolder);
  }
}
