import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/models/user_data.dart';
import 'package:zenith/services/dao/weight_entry_dao.dart';

import '../../helpers/test_database.dart';

void main() {
  useTestDatabase();

  final dao = WeightEntryDao();

  test('returns the entries of one user, oldest first', () async {
    Future<void> add(String user, int day, double value) =>
        dao.addWeightEntryForUser(
          user,
          WeightEntry(timestamp: DateTime(2026, 6, day, 7, 30), value: value),
        );
    await add('a', 3, 81.5);
    await add('b', 2, 60);
    await add('a', 1, 80);

    final entries = await dao.getWeightEntriesByUserId('a');

    expect(entries.map((e) => (e.timestamp, e.value)), [
      (DateTime(2026, 6, 1, 7, 30), 80.0),
      (DateTime(2026, 6, 3, 7, 30), 81.5),
    ]);
    expect(await dao.getWeightEntriesByUserId('missing'), isEmpty);
  });
}
