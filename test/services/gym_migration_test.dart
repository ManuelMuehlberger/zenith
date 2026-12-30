import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';
import 'package:zenith/services/dao/exercise_dao.dart';
import 'package:zenith/services/database_helper.dart';
import 'package:zenith/services/export_import_service.dart';
import 'package:zenith/services/gym_migration.dart';
import 'package:zenith/services/user_service.dart';

import '../helpers/test_database.dart';
import '../helpers/version18.dart';
import '../helpers/version29.dart';

final class _Picked extends PlatformFile {
  _Picked(this.path);

  @override
  final String path;

  @override
  Never noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

void main() {
  useTestDatabase();

  Future<Database> database() => DatabaseHelper().database;

  Future<Map<String, int>> switches([Database? of]) async => {
    for (final row in await (of ?? await database()).query('GymMachine'))
      row['exerciseSlug']! as String: row['loadsPlates']! as int,
  };

  Future<List<Object?>> gym([Database? of]) async {
    final row = (await (of ?? await database()).query('Gym')).single;
    return [
      for (final column in const [
        'id',
        'name',
        'orderIndex',
        'platesOffKg',
        'platesOffLb',
        'dumbbellsKg',
        'dumbbellsLb',
      ])
        row[column],
    ];
  }

  const ownGym = ['main', '', 0, '25,1.25', '35', '1,2,50,28.5', '5,10,120'];
  const usualGym = ['main', '', 0, '15', '', '', ''];

  /// Opens the data as version 29 left it.
  Future<Database> upgraded({bool withProfile = true}) async {
    final db = await database();
    await fillVersion29(db, withProfile: withProfile);
    await backToVersion29(db);
    await DatabaseHelper().close();
    return database();
  }

  test('a new database has one gym with the usual settings', () async {
    expect(await gym(), usualGym);
    expect(await switches(), isEmpty);
  });

  test('the settings and the switches that differ are taken over', () async {
    final db = await upgraded();

    expect(await db.getVersion(), DatabaseHelper.schemaVersion);
    expect(await gym(), ownGym);
    expect(await switches(), switchesOfVersion29);
    expect(
      {for (final row in await db.query('GymMachine')) row['gymId']},
      {'main'},
    );
    final read = {
      for (final exercise in await ExerciseDao().getAllExercises())
        exercise.slug: exercise.loadsPlates,
    };
    expect(read['leg-press'], isFalse);
    expect(read['leg-extension'], isTrue);
    expect(read['custom-sled'], isTrue);
    expect(read['custom-old-sled'], isTrue);
    expect(read['custom-rope'], isFalse);
    expect(read['hack-squat-machine'], isTrue);
    expect(read['bench-press'], isFalse);
  });

  test('nothing else changes in the upgrade', () async {
    final db = await database();
    await fillVersion29(db);
    Future<Object> rest(Database db) async => [
      await db.query('UserData'),
      await db.query('Exercise', orderBy: 'rowid'),
    ];
    final before = await rest(db);
    await backToVersion29(db);
    await DatabaseHelper().close();

    expect(await rest(await database()), before);
  });

  test('without a profile there is a gym with the usual settings', () async {
    await upgraded(withProfile: false);

    expect(await gym(), usualGym);
    expect(await switches(), switchesOfVersion29);
  });

  test('the upgrade from 29 gives the gym a highest level of 20', () async {
    final db = await upgraded();

    expect((await db.query('Gym')).single['highestLevel'], 20);
  });

  test('version 30 gets the highest level and keeps its gym', () async {
    final db = await database();
    await db.update('Gym', {'platesOffKg': '20'});
    await backToVersion30(db);
    await DatabaseHelper().close();

    final upgraded = await database();

    expect(await upgraded.getVersion(), DatabaseHelper.schemaVersion);
    expect((await gym(upgraded))[3], '20');
    expect((await upgraded.query('Gym')).single['highestLevel'], 20);
  });

  test('running it again overwrites nothing', () async {
    final db = await upgraded();
    await db.update('Gym', {'platesOffKg': '20'});
    await db.delete('GymMachine', where: "exerciseSlug = 'leg-press'");

    await GymMigration.run(db);

    expect((await gym())[3], '20');
    expect(await switches(), isNot(contains('leg-press')));
    expect(await countRows('Gym'), 1);
  });

  test('a database from before the plates gets the usual ones', () async {
    final path = await DatabaseHelper().databasePath;
    await createVersion18(path, (db) async {
      await db.insert('UserData', {
        'id': 'me',
        'name': 'Alex',
        'birthdate': '1990-01-01',
        'createdAt': '2026-01-01',
      });
    });

    expect(await gym(), usualGym);
    expect(await switches(), isEmpty);
    expect(
      (await ExerciseDao().getExerciseBySlug('leg-press'))!.loadsPlates,
      isTrue,
    );
  });

  group('a backup', () {
    late Directory folder;

    setUp(() => folder = Directory.systemTemp.createTempSync('zenith_gym'));
    tearDown(() => folder.deleteSync(recursive: true));

    ExportImportService serviceFor(String path) =>
        ExportImportService.withDependencies(
          databaseHelper: DatabaseHelper(),
          pickFile: ({required type}) async => _Picked(path),
          tempDirectoryProvider: () => folder,
          reloadServices: () async {},
        );

    /// A file with [change] made to a copy of the data.
    Future<String> backup(Future<void> Function(Database db) change) async {
      await database();
      await DatabaseHelper().close();
      final path = '${folder.path}/backup.db';
      await File(await DatabaseHelper().databasePath).copy(path);
      final db = await openDatabase(path, singleInstance: false);
      await change(db);
      await db.close();
      return path;
    }

    test('of version 29 is restored with its gym', () async {
      final path = await backup((db) async {
        await fillVersion29(db);
        await backToVersion29(db);
      });

      expect(await serviceFor(path).importData(), isTrue);

      expect(await gym(), ownGym);
      expect(await switches(), switchesOfVersion29);
      await UserService.instance.reloadProfile();
      expect(UserService.instance.currentGym.platesOffKg, [25, 1.25]);
      expect(UserService.instance.currentGym.dumbbellsLb, [5, 10, 120]);
    });

    test('of version 30 is restored with a highest level of 20', () async {
      final path = await backup((db) async {
        await db.update('Gym', {'platesOffKg': '20'});
        await backToVersion30(db);
      });

      expect(await serviceFor(path).importData(), isTrue);

      final row = (await (await database()).query('Gym')).single;
      expect((row['platesOffKg'], row['highestLevel']), ('20', 20));
    });

    test('of today is restored with its gym', () async {
      final path = await backup((db) async {
        await db.update('Gym', {
          'platesOffKg': '20',
          'dumbbellsLb': '5',
          'highestLevel': 32,
        });
        await db.insert('GymMachine', {
          'gymId': 'main',
          'exerciseSlug': 'leg-press',
          'loadsPlates': 0,
        });
      });

      expect(await serviceFor(path).importData(), isTrue);

      expect(await gym(), ['main', '', 0, '20', '', '', '5']);
      await UserService.instance.reloadProfile();
      expect(UserService.instance.currentGym.highestLevel, 32);
      expect(await switches(), {'leg-press': 0});
    });

    test('that is saved holds the gym', () async {
      final db = await database();
      await db.update('Gym', {'platesOffKg': '20'});
      await ExerciseDao().setLoadsPlates('leg-press', false);
      String? saved;
      await ExportImportService.withDependencies(
        databaseHelper: DatabaseHelper(),
        tempDirectoryProvider: () => folder,
        shareFiles: (files, {subject}) async {
          saved = '${folder.path}/saved.db';
          File(files.single.path).copySync(saved!);
          return null;
        },
      ).exportData();

      final file = await openDatabase(saved!, singleInstance: false);
      expect((await gym(file))[3], '20');
      expect(await switches(file), {'leg-press': 0});
      await file.close();
    });
  });
}
