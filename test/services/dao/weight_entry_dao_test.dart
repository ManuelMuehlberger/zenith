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

  test('one entry stays for a replaced day and keeps its id', () async {
    final dao = WeightEntryDao();
    final first = await dao.replaceDay(
      'user',
      WeightEntry(timestamp: DateTime(2026, 6, 1, 8), value: 80),
    );

    final second = await dao.replaceDay(
      'user',
      WeightEntry(timestamp: DateTime(2026, 6, 1, 22), value: 81),
    );

    expect(second.single.id, first.single.id);
    expect(second.single.value, 81);
  });

  test('weights of the health app stay beside the own one of a day', () async {
    WeightEntry read(String id, int day, double kg) => WeightEntry.fromHealth(
      id,
      timestamp: DateTime(2026, 6, day, 7),
      value: kg,
    );
    await dao.replaceDay(
      'user',
      WeightEntry(timestamp: DateTime(2026, 6, 1, 8), value: 80),
    );

    await dao.keepHealthWeights('user', [read('A', 1, 82), read('B', 2, 83)]);
    await dao.replaceDay(
      'user',
      WeightEntry(timestamp: DateTime(2026, 6, 1, 9), value: 81),
    );
    final entries = await dao.keepHealthWeights(
      'user',
      [read('A', 1, 82.5)],
      gone: [WeightEntry.idFromHealth('B')],
    );

    expect(entries.map((entry) => entry.value), [82.5, 81]);
  });

  test('a day is put as given, the days beside it and others stay', () async {
    WeightEntry at(int day, int hour, double kg) =>
        WeightEntry(timestamp: DateTime(2026, 6, day, hour), value: kg);
    for (final entry in [at(1, 23, 80), at(2, 0, 81), at(2, 23, 82)]) {
      await dao.addWeightEntryForUser('user', entry);
    }
    await dao.addWeightEntryForUser('other', at(2, 9, 60));

    final gone = await dao.putDay('user', DateTime(2026, 6, 2), const []);
    expect(gone.map((entry) => entry.value), [80]);

    final put = await dao.putDay('user', DateTime(2026, 6, 2), [at(2, 9, 83)]);
    expect(put.map((entry) => entry.value), [80, 83]);
    expect(await dao.getWeightEntriesByUserId('other'), hasLength(1));
  });
}
