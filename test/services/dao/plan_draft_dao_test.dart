import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/dao/plan_draft_dao.dart';
import 'package:zenith/services/database_helper.dart';

import '../../helpers/test_database.dart';

void main() {
  useTestDatabase();

  final dao = PlanDraftDao();

  test('reads what an earlier version left until it is cleared', () async {
    expect(await dao.read(), isNull);
    final db = await DatabaseHelper().database;
    await db.insert('PlanDraft', {
      'planId': 'a',
      'content': 'first',
      'changedAt': DateTime(2026).toIso8601String(),
    });

    expect(await dao.read(), 'first');
    await dao.clear();
    expect(await dao.read(), isNull);
    expect(await countRows('PlanDraft'), 0);
  });
}
