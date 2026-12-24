import 'package:sqflite/sqflite.dart';

import '../database_helper.dart';

// policy: allow-public-api the unsaved changes of one workout.
/// The PlanDraft table. It holds one row at most.
class PlanDraftDao {
  final DatabaseHelper _helper = DatabaseHelper();

  Future<String?> read() async {
    final db = await _helper.database;
    final rows = await db.query('PlanDraft', columns: ['content'], limit: 1);
    return rows.firstOrNull?['content'] as String?;
  }

  Future<void> replace(
    String planId,
    String content,
    DateTime changedAt,
  ) async {
    final db = await _helper.database;
    await db.transaction((txn) async {
      await txn.delete('PlanDraft');
      await txn.insert('PlanDraft', {
        'planId': planId,
        'content': content,
        'changedAt': changedAt.toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
  }

  Future<void> clear() async {
    final db = await _helper.database;
    await db.delete('PlanDraft');
  }
}
