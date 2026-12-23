import '../../models/workout_template.dart';
import 'base_dao.dart';
import 'cover_assignment.dart';

class WorkoutTemplateDao extends BaseDao<WorkoutTemplate> {
  WorkoutTemplateDao() : super('WorkoutTemplateDao');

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
}
