import '../database_helper.dart';

// policy: allow-public-api the unsaved changes of one workout.
/// The PlanDraft table of earlier versions. It holds one row at most and is
/// only read and emptied.
class PlanDraftDao {
  final DatabaseHelper _helper = DatabaseHelper();

  Future<String?> read() async {
    final db = await _helper.database;
    final rows = await db.query('PlanDraft', columns: ['content'], limit: 1);
    return rows.firstOrNull?['content'] as String?;
  }

  Future<void> clear() async {
    final db = await _helper.database;
    await db.delete('PlanDraft');
  }
}
