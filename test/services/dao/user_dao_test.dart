import 'package:zenith/models/gym.dart';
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
    units: Units.imperial,
    weightHistory: [entry],
    createdAt: DateTime(2026),
  );

  test('stores every column', () => expectStoresEveryColumn(dao, user));

  test('reads the settings back', () async {
    await dao.saveWithWeightHistory(
      user.copyWith(
        figure: 'male',
        weeklyGoal: 5,
        restSeconds: 90,
        vibrate: false,
      ),
    );

    final stored = (await dao.getAll()).single;

    expect(stored.figure, 'male');
    expect(stored.weeklyGoal, 5);
    expect(stored.restSeconds, 90);
    expect(stored.vibrate, isFalse);
  });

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

  test('the first user takes over weights that have none', () async {
    final db = await dao.database;
    await db.insert('WeightEntry', {
      'id': 'restored',
      'userDataId': 'gone',
      'timestamp': '2026-05-01T00:00:00.000',
      'value': 82.0,
    });

    await dao.saveWithWeightHistory(user);

    final kept = await weights.getWeightEntriesByUserId(user.id);
    expect(kept.map((entry) => entry.value), [82, 80]);
  });

  test('writes the gym with the user, or neither', () async {
    await dao.saveWithWeightHistory(user, gym: Gym(platesOffKg: [20]));
    expect((await dao.readGym()).platesOffKg, [20]);

    await failWritesTo('Gym', operation: 'UPDATE');
    await expectLater(
      dao.saveWithWeightHistory(
        user.copyWith(name: 'Other'),
        gym: Gym(platesOffKg: [10]),
      ),
      throwsException,
    );
    await dropTrigger('Gym');

    expect((await dao.readGym()).platesOffKg, [20]);
    expect((await dao.getAll()).single.name, user.name);
  });
}
