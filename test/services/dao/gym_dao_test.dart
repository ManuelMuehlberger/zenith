import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';
import 'package:zenith/models/gym.dart';
import 'package:zenith/services/dao/gym_dao.dart';
import 'package:zenith/services/database_helper.dart';

import '../../helpers/test_database.dart';

void main() {
  useTestDatabase();

  const dao = GymDao();
  Future<Database> database() => DatabaseHelper().database;

  Future<List<Object?>> rows() async => [
    for (final row in await (await database()).query(
      'GymMachine',
      orderBy: 'exerciseSlug',
    ))
      (row['gymId'], row['exerciseSlug'], row['loadsPlates']),
  ];

  test('the usual is on for the bundled plate machines only', () {
    bool usual(String slug, {bool own = false}) =>
        GymDao.usuallyTakesPlates(slug, isOwn: own);

    expect(usual('leg-press'), isTrue);
    expect(usual('bench-press'), isFalse);
    expect(usual('leg-press', own: true), isFalse);
  });

  test('writes the gym, also one that is not there yet', () async {
    final db = await database();
    await dao.write(db, Gym(platesOffKg: [20]));
    expect((await dao.read(db)).platesOffKg, [20]);
    expect(await countRows('Gym'), 1);

    await db.delete('Gym');
    expect((await dao.read(db)).platesOffKg, [15]);
    await dao.write(db, Gym(platesOffKg: [10]));
    expect((await dao.read(db)).platesOffKg, [10]);
  });

  test('a row is kept only where the switch differs from the usual', () async {
    final db = await database();

    await dao.setSwitch(db, 'leg-press', loadsPlates: true);
    await dao.setSwitch(db, 'bench-press', loadsPlates: false);
    expect(await rows(), isEmpty);

    await dao.setSwitch(db, 'leg-press', loadsPlates: false);
    await dao.setSwitch(db, 'bench-press', loadsPlates: true);
    await dao.setSwitch(db, 'bench-press', loadsPlates: true);
    expect(await rows(), [
      ('main', 'bench-press', 1),
      ('main', 'leg-press', 0),
    ]);
    expect(await dao.switches(db), {'bench-press': true, 'leg-press': false});

    await dao.setSwitch(db, 'leg-press', loadsPlates: true);
    await dao.setSwitch(db, 'bench-press', loadsPlates: false);
    expect(await rows(), isEmpty);
  });

  test('an exercise that is not there gets no switch', () async {
    await dao.setSwitch(await database(), 'gone', loadsPlates: true);

    expect(await rows(), isEmpty);
  });

  test('only the switches of the gym in use are read', () async {
    final db = await database();
    await db.insert('Gym', {'id': 'away', 'orderIndex': 1});
    await db.insert('GymMachine', {
      'gymId': 'away',
      'exerciseSlug': 'leg-press',
      'loadsPlates': 0,
    });

    expect(await dao.switches(db), isEmpty);
  });
}
