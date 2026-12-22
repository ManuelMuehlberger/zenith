import '../../models/typedefs.dart';
import '../../models/workout_achievement.dart';
import 'base_dao.dart';

// policy: allow-public-api DAO used by workout achievement persistence flows.
class WorkoutAchievementDao extends BaseDao<WorkoutAchievement> {
  WorkoutAchievementDao() : super('WorkoutAchievementDao');

  @override
  String get tableName => 'WorkoutAchievement';

  @override
  WorkoutAchievement fromMap(Map<String, dynamic> map) {
    return WorkoutAchievement.fromMap(map);
  }

  @override
  Map<String, dynamic> toMap(WorkoutAchievement achievement) {
    return achievement.toMap();
  }

  Future<Map<WorkoutId, List<WorkoutAchievement>>> getAchievementsByWorkoutIds(
    List<WorkoutId> workoutIds,
  ) async {
    final achievements = await getWhereIn(
      'workoutId',
      workoutIds,
      orderBy: 'earnedAt ASC, title ASC',
    );
    final grouped = <WorkoutId, List<WorkoutAchievement>>{};
    for (final achievement in achievements) {
      grouped.putIfAbsent(achievement.workoutId, () => []).add(achievement);
    }
    return grouped;
  }

  Future<void> replaceAchievementsForWorkout(
    WorkoutId workoutId,
    List<WorkoutAchievement> achievements,
  ) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete(
        tableName,
        where: 'workoutId = ?',
        whereArgs: [workoutId],
      );
      for (final achievement in achievements) {
        await txn.insert(tableName, toMap(achievement));
      }
    });
  }
}
