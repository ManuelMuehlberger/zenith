import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';
import 'package:zenith/services/database_helper.dart';
import 'package:zenith/services/merge/merge_rows.dart';

import '../../helpers/version29.dart';
import 'merge_fixtures.dart';
import 'merge_harness.dart';

/// Adding a backup where plates, dumbbells and switches are concerned: the gym
/// of the phone stays, and an exercise that comes brings its switch.
void main() {
  final harness = MergeHarness();
  setUp(harness.setUp);
  tearDown(harness.tearDown);

  Row machine(String slug, {bool plates = true, String gym = 'main'}) => {
    'gymId': gym,
    'exerciseSlug': slug,
    'loadsPlates': plates ? 1 : 0,
  };

  /// A phone with its own gym, a sled and a switched leg press.
  Data phone() => Data()
    ..exercise('custom-mine', 'Mine')
    ..exercise('leg-press', 'Leg press', own: false)
    ..workout('here', slugs: ['custom-mine'])
    ..add('GymMachine', machine('leg-press', plates: false));

  /// The harness puts the rows of [data] beside the gym of its empty database.
  Future<void> phoneHas(Data data) async {
    await harness.phoneHas(data);
    await (await harness.database).update('Gym', {'platesOffKg': '25'});
  }

  Future<void> pick(Data data, {String plates = '20'}) async {
    await harness.pick(data);
    final db = await openDatabase(harness.picked!, singleInstance: false);
    await db.update('Gym', {'platesOffKg': plates, 'dumbbellsKg': '1,2,3'});
    await db.close();
  }

  Future<Map<String, int>> switches() async => {
    for (final row in await harness.rows('GymMachine'))
      row['exerciseSlug']! as String: row['loadsPlates']! as int,
  };

  Future<Object?> phoneGym() async => (await harness.rows('Gym')).single;

  /// A backup with a new own machine that takes plates, one as usual, and a
  /// switch of an exercise the phone has too.
  Data backup() => Data()
    ..exercise('custom-sled', 'Sled')
    ..exercise('custom-rope', 'Rope')
    ..exercise('leg-press', 'Leg press', own: false)
    ..workout('w', slugs: ['leg-press'])
    ..add('GymMachine', machine('custom-sled'))
    ..add('GymMachine', machine('leg-press'));

  test('the gym of the phone stays and a new exercise brings its switch, '
      'and taking it back removes the switch', () async {
    await phoneHas(phone());
    await pick(backup());
    final before = await harness.dump();
    final gymBefore = await phoneGym();

    final picked = (await harness.service.openBackup())!;
    final added = await picked.add();
    await picked.close();

    expect(await phoneGym(), gymBefore);
    expect(await switches(), {'leg-press': 0, 'custom-sled': 1});
    expectUntouched(before, await harness.dump());

    await harness.service.takeBack(added);
    expect(await harness.dump(), before);
  });

  test('a backup of version 30 is added, and the highest level of the phone '
      'stays', () async {
    await phoneHas(phone());
    await (await harness.database).update('Gym', {'highestLevel': 32});
    await harness.pick(backup());
    final file = await openDatabase(harness.picked!, singleInstance: false);
    await backToVersion30(file);
    await file.close();
    final gymBefore = await phoneGym();

    final picked = (await harness.service.openBackup())!;
    await picked.add();
    await picked.close();

    expect(await phoneGym(), gymBefore);
    expect(await switches(), {'leg-press': 0, 'custom-sled': 1});
  });

  test('a backup of version 29 brings the switch of its column', () async {
    await phoneHas(phone());
    await harness.pick(Data.empty());
    final file = await openDatabase(harness.picked!, singleInstance: false);
    await fillVersion29(file);
    await backToVersion29(file);
    await file.close();
    final before = await harness.dump();
    final gymBefore = await phoneGym();

    final picked = (await harness.service.openBackup())!;
    final added = await picked.add();
    await picked.close();

    expect(await phoneGym(), gymBefore);
    // The bundled ones stay as on the phone, a deleted one does not come.
    expect(await switches(), {'leg-press': 0, 'custom-sled': 1});
    expect(await harness.rows('Exercise', "slug = 'custom-rope'"), isNotEmpty);
    expectUntouched(before, await harness.dump());

    await harness.service.takeBack(added);
    expect(await harness.dump(), before);
  });

  test('the switch follows an exercise that gets another slug', () async {
    await phoneHas(
      Data()
        ..exercise('custom-sled', 'Another')
        ..add('GymMachine', machine('custom-sled', plates: false)),
    );
    await pick(
      Data()
        ..exercise('custom-sled', 'Sled')
        ..add('GymMachine', machine('custom-sled')),
    );

    final picked = (await harness.service.openBackup())!;
    final added = await picked.add();
    await picked.close();

    final sled = (await harness.rows('Exercise', "name = 'Sled'")).single;
    expect(await switches(), {'custom-sled': 0, sled['slug']! as String: 1});

    await harness.service.takeBack(added);
    expect(await switches(), {'custom-sled': 0});
  });

  test(
    'an exercise with the same name keeps the switch of the phone',
    () async {
      await phoneHas(
        Data()
          ..exercise('custom-sled', 'Sled')
          ..exercise('leg-press', 'Leg press', own: false),
      );
      await pick(backup());

      final picked = (await harness.service.openBackup())!;
      await picked.add();
      await picked.close();

      expect(await switches(), isEmpty);
    },
  );

  test('a switch that was left over does not go to another exercise', () async {
    await phoneHas(
      Data()
        ..exercise('leg-press', 'Leg press', own: false)
        ..add('GymMachine', machine('custom-sled', plates: false)),
    );
    await pick(backup());

    final picked = (await harness.service.openBackup())!;
    await picked.add();
    await picked.close();

    final sled = (await harness.rows('Exercise', "name = 'Sled'")).single;
    expect(sled['slug'], isNot('custom-sled'));
    expect(await switches(), {'custom-sled': 0, sled['slug']! as String: 1});
  });

  test('a switch of a gym the backup is not in does not come', () async {
    await phoneHas(phone());
    await pick(
      backup()
        ..add('Gym', {'id': 'away', 'orderIndex': 1})
        ..add('GymMachine', machine('custom-rope', gym: 'away')),
    );

    final picked = (await harness.service.openBackup())!;
    await picked.add();
    await picked.close();

    expect(await switches(), {'leg-press': 0, 'custom-sled': 1});
  });

  for (final (slug, plates) in const [('custom-rope', 1), ('custom-sled', 0)]) {
    test('$slug switched after it came stays when taken back', () async {
      await phoneHas(phone());
      await pick(backup());
      final picked = (await harness.service.openBackup())!;
      final added = await picked.add();
      await picked.close();
      final db = await harness.database;
      await db.delete('GymMachine', where: "exerciseSlug = '$slug'");
      if (plates == 1) await db.insert('GymMachine', machine(slug));

      await harness.service.takeBack(added);

      expect(await harness.rows('Exercise', "slug = '$slug'"), isNotEmpty);
      expect(await switches(), {'leg-press': 0, if (plates == 1) slug: 1});
    });
  }

  test('a phone without own data takes the gym when it restores', () async {
    await harness.phoneHas(Data.empty());
    await pick(backup());

    final picked = (await harness.service.openBackup())!;
    expect(picked.contents.isPhoneEmpty, isTrue);
    await harness.service.replaceWithOpened();
    await picked.close();

    final db = await DatabaseHelper().database;
    expect((await db.query('Gym')).single['platesOffKg'], '20');
    expect((await switches())['custom-sled'], 1);
    expect(File('${harness.live}.import').existsSync(), isFalse);
  });

  test('a backup without the gym tables of its version is refused', () async {
    await phoneHas(phone());
    await harness.pick(backup());
    final file = await openDatabase(harness.picked!, singleInstance: false);
    await file.execute('DROP TABLE GymMachine');
    await file.close();

    await expectLater(harness.service.openBackup(), throwsException);
  });
}
