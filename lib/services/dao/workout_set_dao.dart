import '../../models/typedefs.dart';
import '../../models/workout_set.dart';
import 'base_dao.dart';

class WorkoutSetDao extends BaseDao<WorkoutSet> {
  WorkoutSetDao() : super('WorkoutSetDao');

  @override
  String get tableName => 'WorkoutSet';

  @override
  WorkoutSet fromMap(Map<String, dynamic> map) {
    return WorkoutSet.fromMap(map);
  }

  @override
  Map<String, dynamic> toMap(WorkoutSet workoutSet) {
    return {
      'id': workoutSet.id,
      'workoutExerciseId': workoutSet.workoutExerciseId,
      'setIndex': workoutSet.setIndex,
      'targetReps': workoutSet.targetReps,
      'targetWeight': workoutSet.targetWeight,
      'targetRestSeconds': workoutSet.targetRestSeconds,
      'targetDurationSeconds': workoutSet.targetDurationSeconds,
      'targetDifficulty': workoutSet.targetDifficulty,
      'actualReps': workoutSet.actualReps,
      'actualWeight': workoutSet.actualWeight,
      'actualDurationSeconds': workoutSet.actualDurationSeconds,
      'actualDifficulty': workoutSet.actualDifficulty,
      'isCompleted': workoutSet.isCompleted ? 1 : 0,
    };
  }

  Future<List<WorkoutSet>> getWorkoutSetsByWorkoutExerciseIds(
    List<WorkoutExerciseId> workoutExerciseIds,
  ) => getWhereIn(
    'workoutExerciseId',
    workoutExerciseIds,
    orderBy: 'setIndex ASC',
  );

  /// Update workout set
  Future<int> updateWorkoutSet(WorkoutSet workoutSet) async {
    return await update(workoutSet);
  }
}
