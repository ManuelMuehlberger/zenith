import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/dao/plan_draft_dao.dart';

import '../../helpers/test_database.dart';

void main() {
  useTestDatabase();

  final dao = PlanDraftDao();

  test('one draft at most, until it is cleared', () async {
    expect(await dao.read(), isNull);

    await dao.replace('a', 'first', DateTime(2026));
    await dao.replace('b', 'second', DateTime(2026));

    expect(await dao.read(), 'second');
    expect(await countRows('PlanDraft'), 1);
    await dao.clear();
    expect(await dao.read(), isNull);
  });
}
