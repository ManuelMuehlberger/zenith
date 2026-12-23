import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/constants/app_constants.dart';
import 'package:zenith/models/user_data.dart';
import 'package:zenith/services/dao/user_dao.dart';
import 'package:zenith/services/dao/weight_entry_dao.dart';

import '../../helpers/test_database.dart';

void main() {
  useTestDatabase();

  final dao = UserDao();
  final weights = WeightEntryDao();
  final entry = WeightEntry(timestamp: DateTime(2026, 6, 1), value: 80);
  final user = UserData(
    name: 'Test',
    birthdate: DateTime(1990, 5, 4),
    units: Units.imperial,
    weightHistory: [entry],
    createdAt: DateTime(2026),
    theme: 'dark',
  );

  test('stores every column', () => expectStoresEveryColumn(dao, user));

  test('saves a user with new and changed weights', () async {
    await dao.saveWithWeightHistory(user);
    final later = WeightEntry(timestamp: DateTime(2026, 6, 2), value: 81);

    await dao.saveWithWeightHistory(
      user.copyWith(
        weightHistory: [
          WeightEntry(id: entry.id, timestamp: entry.timestamp, value: 79),
          later,
        ],
      ),
    );

    final stored = await weights.getWeightEntriesByUserId(user.id);
    expect(stored.map((entry) => entry.value), [79, 81]);
    expect(await countRows('UserData'), 1);
  });

  test('deletes all users with their weights', () async {
    await dao.saveWithWeightHistory(user);

    await dao.deleteAllUsers();

    expect(await countRows('UserData'), 0);
    expect(await countRows('WeightEntry'), 0);
  });
}
