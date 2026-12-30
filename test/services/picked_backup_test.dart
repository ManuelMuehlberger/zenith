import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';
import 'package:zenith/services/database_helper.dart';
import 'package:zenith/services/export_import_service.dart';
import 'package:zenith/services/picked_backup.dart';

import '../helpers/version18.dart';
import 'merge/merge_fixtures.dart';
import 'merge/merge_harness.dart';

void main() {
  test('the name of a file says when it was saved', () {
    final now = DateTime(2026, 12, 30, 14);
    DateTime? at(String name) => savedAtOf(name, now: now);

    expect(
      at('zenith_backup_2026-12-03_09-05.db'),
      DateTime(2026, 12, 3, 9, 5),
    );
    expect(at('zenith_backup_2026-12-30_16-00 (2).db')?.hour, 16);
    final earlier = DateTime(2026, 11, 2, 8);
    expect(at('zenith_backup_${earlier.millisecondsSinceEpoch}.db'), earlier);
    for (final name in [
      'backup.db',
      'zenith_backup_2026-02-31_09-05.db',
      'zenith_backup_2026-12-03_25-05.db',
      'zenith_backup_2027-12-03_09-05.db',
      'zenith_backup_2026-12-03.db',
      'zenith_backup_17000000000001.db',
      'zenith_backup_9999999999999.db',
    ]) {
      expect(at(name), isNull, reason: name);
    }
  });

  group('a picked backup', () {
    final harness = MergeHarness();
    setUp(harness.setUp);
    tearDown(harness.tearDown);

    Future<void> addAll() async {
      final picked = (await harness.service.openBackup())!;
      await picked.add();
      await picked.close();
    }

    test('is compared without being written', () async {
      await harness.phoneHas(Data()..workout('mine'));
      final path = await harness.pick(
        Data()
          ..exercise('custom-a', 'Sled')
          ..plan('p', 'Push day', slugs: ['custom-a'])
          ..workout('w', at: DateTime(2026, 12, 2))
          ..workout('mine')
          ..weight('a', DateTime(2026, 4), 80),
      );
      final bytes = File(path).readAsBytesSync();

      final picked = (await harness.service.openBackup())!;
      final contents = picked.contents;
      await picked.add();
      await picked.close();

      expect((contents.onlyInBackup, contents.inBoth), (1, 1));
      expect((contents.bodyWeights, contents.ownExercises), (1, 1));
      expect(contents.plans, ['Push day']);
      expect(contents.savedAt, DateTime(2026, 12, 3, 9, 5));
      expect(contents.lastWorkout, DateTime(2026, 12, 2));
      expect(contents.isPhoneEmpty, isFalse);
      expect(File(path).readAsBytesSync(), bytes);
      expect(harness.extraFiles, {'workout_tracker.db.good'});
    });

    test('is told in full for a phone without own data', () async {
      await harness.phoneHas(Data()..exercise('squat', 'Squat', own: false));
      await harness.pick(
        Data()
          ..workout('a')
          ..workout('b'),
        name: 'backup.db',
      );
      final picked = (await harness.service.openBackup())!;
      expect(picked.contents.isPhoneEmpty, isTrue);
      expect(picked.contents.onlyInBackup, 2);
      expect(picked.contents.savedAt, isNull);
      await picked.close();
    });

    test('can replace everything instead', () async {
      await harness.phoneHas(Data()..workout('mine'));
      await harness.pick(
        Data(user: 'other')..workout('w', cover: 'a.jpg'),
        pictures: {
          'a.jpg': [1],
        },
      );
      final picked = (await harness.service.openBackup())!;
      await harness.service.replaceWithOpened();
      await picked.close();
      expect((await harness.rows('Workout')).single['id'], 'w');
      expect((await harness.rows('UserData')).single['id'], 'other');
      expect(harness.pictures().keys, ['a.jpg']);
      expect(harness.extraFiles, {'workout_tracker.db.good'});
    });

    test('cannot replace anything once its copy is gone', () async {
      await harness.phoneHas(Data()..workout('mine'));
      await harness.pick(Data()..workout('w'));
      final picked = (await harness.service.openBackup())!;
      await picked.close();
      final before = await harness.dump();
      await expectLater(
        harness.service.replaceWithOpened(),
        throwsA(isA<Exception>()),
      );
      expect(await harness.dump(), before);
    });

    test('is refused if a row in it cannot be read', () async {
      await harness.phoneHas(Data()..workout('mine'));
      final before = await harness.dump();
      for (final (table, column) in [
        ('Workout', 'startedAt'),
        ('WorkoutAchievement', 'earnedAt'),
        ('ExerciseSwitch', 'switchedAt'),
        ('WeightEntry', 'timestamp'),
        ('WorkoutSet', 'targetReps'),
      ]) {
        final backup = Data()
          ..workout('w')
          ..award('a', 'w')
          ..switched(1, 'w', 'squat', 'row')
          ..weight('a', DateTime(2026), 80);
        backup[table].first[column] = 'yesterday';
        await harness.pick(backup);
        await expectLater(
          harness.service.openBackup(),
          throwsA(
            isA<BackupRejectedException>().having(
              (error) => error.isDamaged,
              'isDamaged',
              isTrue,
            ),
          ),
          reason: '$table.$column',
        );
        expect(await harness.dump(), before);
        expect(harness.extraFiles, isEmpty);
      }
    });

    test('of a newer version, damaged or no backup is refused', () async {
      await harness.phoneHas(Data()..workout('mine'));
      final before = await harness.dump();
      final path = await harness.pick(Data()..workout('w'));
      final whole = File(path).readAsBytesSync();
      final db = await openDatabase(path, singleInstance: false);
      await db.setVersion(DatabaseHelper.schemaVersion + 1);
      await db.close();
      final newer = File(path).readAsBytesSync();
      final damaged = [...whole]
        ..fillRange(whole.length ~/ 3, whole.length ~/ 2, 0x5A);
      for (final (name, bytes, matcher) in [
        ('newer', newer, (BackupRejectedException e) => e.isTooNew),
        ('damaged', damaged, (BackupRejectedException e) => e.isDamaged),
        ('text', 'hello'.codeUnits, (BackupRejectedException e) => true),
        ('nothing', <int>[], (BackupRejectedException e) => true),
      ]) {
        File(path).writeAsBytesSync(bytes);
        await expectLater(
          harness.service.openBackup(),
          throwsA(isA<BackupRejectedException>().having(matcher, name, isTrue)),
        );
        expect(await harness.dump(), before, reason: name);
        expect(harness.extraFiles, isEmpty, reason: name);
      }
    });

    test('that cannot be upgraded changes nothing', () async {
      await harness.phoneHas(Data()..workout('mine'));
      final before = await harness.dump();
      final path = await harness.pick(Data()..workout('w'));
      final db = await openDatabase(path, singleInstance: false);
      await db.execute('DROP TABLE WorkoutAchievement');
      await db.execute('CREATE TABLE WorkoutAchievement (id TEXT)');
      await db.setVersion(9);
      await db.close();
      await expectLater(harness.service.openBackup(), throwsException);
      expect(await harness.dump(), before);
      expect(harness.extraFiles, isEmpty);
    });

    test('nothing happens if none is picked', () async {
      await harness.phoneHas(Data()..workout('mine'));
      expect(await harness.service.openBackup(), isNull);
      expect(harness.extraFiles, isEmpty);
    });

    group('of an earlier version', () {
      Future<void> fill(Database db) async {
        await db.insert('UserData', {
          'id': 'old',
          'name': 'Alex',
          'birthdate': '1990-01-01',
          'units': 'imperial',
          'createdAt': '2025-01-01',
        });
        await db.insert('Exercise', {
          'slug': 'custom-a',
          'name': 'Sled',
          'primaryMuscleGroup': 'Chest',
          'isCustom': 1,
        });
        await db.insert('WorkoutFolder', {'id': 'f', 'name': 'Gym'});
        await db.insert('WorkoutTemplate', {
          'id': 'p',
          'name': 'Push',
          'folderId': 'f',
        });
        await db.insert('Workout', {
          'id': 'w',
          'name': 'Push',
          'status': 2,
          'templateId': 'p',
          'startedAt': '2025-03-04T18:00:00.000',
          'completedAt': '2025-03-04T19:00:00.000',
        });
        for (final (id, owner) in [('e', 'workoutId'), ('t', 'x')]) {
          await db.insert('WorkoutExercise', {
            'id': id,
            if (owner == 'workoutId') 'workoutId': 'w',
            if (owner != 'workoutId') 'workoutTemplateId': 'p',
            'exerciseSlug': 'custom-a',
            'orderIndex': 0,
          });
          await db.insert('WorkoutSet', {
            'id': '$id-s',
            'workoutExerciseId': id,
            'setIndex': 0,
            'targetWeight': 100.0,
            'actualReps': 8,
            'actualWeight': 100.0,
            'isCompleted': 1,
          });
        }
        await db.insert('WeightEntry', {
          'id': 'kg',
          'userDataId': 'old',
          'timestamp': '2025-03-04T07:00:00.000',
          'value': 200.0,
        });
      }

      Future<void> check(double kg, double bodyKg) async {
        await harness.phoneHas(Data()..workout('mine'));
        final before = await harness.dump();
        await addAll();
        expectUntouched(before, await harness.dump());
        final workout = (await harness.rows('Workout', "id = 'w'")).single;
        expect(workout['templateId'], 'p');
        expect(workout['coverStyle'], isNotNull);
        final set = (await harness.rows('WorkoutSet', "id = 'e-s'")).single;
        expect(set['actualWeight'], closeTo(kg, .01));
        expect(set['kind'], 'normal');
        final weight = (await harness.rows('WeightEntry')).single;
        expect(weight['value'], closeTo(bodyKg, .01));
        expect((await harness.rows('UserData')).single['units'], 'metric');
        final picked = (await harness.service.openBackup())!;
        expect(picked.contents.hasNothingNew, isTrue);
        await picked.close();
      }

      test('is upgraded first', () async {
        harness.picked = '${harness.sandbox.path}/old.db';
        await createVersion18(harness.picked!, fill);
        final bytes = File(harness.picked!).readAsBytesSync();
        await check(100, 200);
        expect(File(harness.picked!).readAsBytesSync(), bytes);
      });

      test('of the redesign is upgraded first', () async {
        harness.picked = '${harness.sandbox.path}/old.db';
        await createVersion20(harness.picked!, fill);
        await check(100, 200);
      });

      test('that has pounds is turned into kg', () async {
        harness.picked = '${harness.sandbox.path}/old.db';
        await createVersion18(harness.picked!, fill);
        final db = await openDatabase(harness.picked!, singleInstance: false);
        await db.setVersion(16);
        await db.close();
        await check(45.36, 90.72);
      });
    });
  });
}
