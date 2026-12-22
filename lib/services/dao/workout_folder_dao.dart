import '../../models/typedefs.dart';
import '../../models/workout_folder.dart';
import 'base_dao.dart';

class WorkoutFolderDao extends BaseDao<WorkoutFolder> {
  WorkoutFolderDao() : super('WorkoutFolderDao');

  @override
  String get tableName => 'WorkoutFolder';

  @override
  WorkoutFolder fromMap(Map<String, dynamic> map) {
    return WorkoutFolder(
      id: map['id'] as WorkoutFolderId,
      name: map['name'] as String,
      parentFolderId: map['parentFolderId'] as WorkoutFolderId?,
      depth: (map['depth'] as int?) ?? 0,
      orderIndex: map['orderIndex'] as int?,
    );
  }

  @override
  Map<String, dynamic> toMap(WorkoutFolder workoutFolder) {
    return {
      'id': workoutFolder.id,
      'name': workoutFolder.name,
      'parentFolderId': workoutFolder.parentFolderId,
      'depth': workoutFolder.depth,
      'orderIndex': workoutFolder.orderIndex,
    };
  }

  /// Get all workout folders ordered by orderIndex
  Future<List<WorkoutFolder>> getAllWorkoutFoldersOrdered() async {
    final db = await database;
    logger.fine('Getting all workout folders ordered by orderIndex');
    try {
      final List<Map<String, dynamic>> maps = await db.query(
        tableName,
        orderBy:
            'depth ASC, parentFolderId ASC, orderIndex ASC, name COLLATE NOCASE ASC',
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

  /// Deletes several folders, or none if that fails.
  Future<void> deleteFolders(Iterable<WorkoutFolderId> ids) async {
    final db = await database;
    await db.transaction((txn) async {
      final batch = txn.batch();
      for (final id in ids) {
        batch.delete(tableName, where: 'id = ?', whereArgs: [id]);
      }
      await batch.commit(noResult: true);
    });
  }
}
