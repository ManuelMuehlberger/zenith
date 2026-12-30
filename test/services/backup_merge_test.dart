import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';
import 'package:zenith/services/backup_merge.dart';
import 'package:zenith/services/database_helper.dart';
import 'package:zenith/services/merge/merge_plan.dart';
import 'package:zenith/services/merge/merge_rows.dart';
import 'package:zenith/services/merge/read_rows.dart';

import 'merge/merge_fixtures.dart';
import 'merge/merge_harness.dart';
import 'merge/random_data.dart';

/// The rules of adding a backup, each against real database files. The names
/// are those of "Adding a backup" in docs/database_schema.md.
void main() {
  final harness = MergeHarness();
  setUp(harness.setUp);
  tearDown(harness.tearDown);

  /// Adds the picked backup and holds that no row of the phone changed.
  Future<AddedBackup> add({
    bool Function(String table, String row)? except,
  }) async {
    final before = await harness.dump();
    final pictures = harness.pictures();
    final picked = (await harness.service.openBackup())!;
    expect(await harness.dump(), before, reason: 'only compared');
    expect(harness.pictures(), pictures);
    final added = await picked.add();
    await picked.close();
    expectUntouched(before, await harness.dump(), except: except);
    for (final MapEntry(:key, :value) in pictures.entries) {
      expect(harness.pictures()[key], value, reason: key);
    }
    return added;
  }

  Future<Row> one(String table, String where) async =>
      (await harness.rows(table, where)).single;

  /// The rows of [data] with every column filled, so that a lost one is seen.
  Future<void> fillAll(Data data) async {
    final db = await harness.database;
    for (final table in mergedTables.keys) {
      final columns = await db.rawQuery('PRAGMA table_info($table)');
      for (final (index, row) in data[table].indexed) {
        for (final column in columns) {
          final name = column['name']! as String;
          if (row[name] != null) continue;
          if ((name == 'workoutId' || name == 'workoutTemplateId') &&
              table == 'WorkoutExercise') {
            continue; // Only one of the two is there.
          }
          row[name] = switch ('${column['type']}'.toUpperCase()) {
            'INTEGER' => index + 1,
            'REAL' => index + .5,
            _ when name == 'lastUsed' => '2026-02-03T10:00:00.000',
            _ when name == 'instructions' => '["Step $index"]',
            _ when name == 'secondaryMuscleGroups' => '["Back"]',
            _ when name == 'muscleActivation' => '{"Chest":$index}',
            _ when name == 'folderId' => 'f',
            _ => '$table $name $index',
          };
        }
      }
    }
  }

  group('W1', () {
    test('a workout on both sides stays as it is on the phone', () async {
      await harness.phoneHas(
        Data()
          ..exercise('custom-a', 'Sled')
          ..workout('w', kg: 60, notes: 'phone')
          ..award('a', 'w'),
      );
      await harness.pick(
        Data()
          ..workout('w', kg: 99, notes: 'backup', slugs: ['squat', 'row'])
          ..award('b', 'w')
          ..switched(1, 'w', 'row', 'squat'),
      );
      final before = await harness.dump();
      await add();
      expect(await harness.dump(), before);
    });
  });

  group('W2', () {
    test('a workout of the backup comes with every column', () async {
      await harness.phoneHas(Data()..workout('mine'));
      final backup = Data()
        ..exercise('custom-a', 'Sled')
        ..folder('f', 'Travel')
        ..plan('p', 'Push', slugs: ['custom-a'], folder: 'f')
        ..workout('w', slugs: ['custom-a', 'custom-a'], plan: 'p')
        ..award('a', 'w')
        ..switched(4, 'w', 'custom-a', 'custom-a')
        ..weight('kg', DateTime(2026, 4, 5, 7), 81.5);
      await fillAll(backup);
      backup['Workout'].single['status'] = 2;
      backup['Exercise'].single['image'] = '';
      backup['Exercise'].single['isArchived'] = 0;
      await harness.pick(backup);

      await add();

      for (final MapEntry(key: table, value: column) in mergedTables.entries) {
        for (final row in backup[table]) {
          final stored = await one(table, "$column = '${row[column]}'");
          // The place in the list is that of the phone.
          final expected = {...stored, ...row};
          if (table == 'WorkoutTemplate' || table == 'WorkoutFolder') {
            expected['orderIndex'] = stored['orderIndex'];
          }
          expect(stored, expected, reason: table);
          expect(row.keys.toSet(), stored.keys.toSet(), reason: table);
        }
      }
    });
  });

  group('W3', () {
    test('a running workout of the backup is not added', () async {
      await harness.phoneHas(Data()..workout('mine'));
      await harness.pick(Data()..workout('w', status: 1));
      final before = await harness.dump();
      await add();
      expect(await harness.dump(), before);
    });

    test('one that runs on the phone goes on', () async {
      await harness.phoneHas(Data()..workout('w', status: 1));
      await harness.pick(
        Data()
          ..workout('w', kg: 99)
          ..workout('other'),
      );
      await add();
      expect((await one('Workout', "id = 'w'"))['status'], 1);
      expect(await harness.rows('Workout'), hasLength(2));
    });
  });

  group('W4', () {
    test('taken ids get others, and what belongs to them follows', () async {
      await harness.phoneHas(
        Data()
          ..workout('w')
          ..award('a', 'w')
          ..switched(1, 'w', 'squat', 'row'),
      );
      final backup = Data()
        ..workout('b', kg: 77)
        ..award('a', 'b')
        ..switched(1, 'b', 'row', 'squat');
      backup['WorkoutExercise'].single['id'] = 'w-e0';
      for (final (index, set) in backup['WorkoutSet'].indexed) {
        set
          ..['id'] = 'w-e0-s$index'
          ..['workoutExerciseId'] = 'w-e0';
      }
      await harness.pick(backup);

      await add();

      final exercise = await one('WorkoutExercise', "workoutId = 'b'");
      final sets = await harness.rows(
        'WorkoutSet',
        "workoutExerciseId = '${exercise['id']}'",
      );
      expect([for (final set in sets) set['targetWeight']], [77, 77]);
      expect(await harness.rows('WorkoutSet'), hasLength(4));
      expect(await harness.rows('WorkoutAchievement'), hasLength(2));
      expect(
        (await one('ExerciseSwitch', "workoutId = 'b'"))['fromSlug'],
        'row',
      );
    });
  });

  group('P1 and P2', () {
    test('the same plan stays one, and workouts name it', () async {
      await harness.phoneHas(
        Data()
          ..plan('p', 'Push', kg: 60)
          ..plan('own', 'Legs', slugs: ['squat', 'row']),
      );
      await harness.pick(
        Data()
          ..plan('p', 'Push it', kg: 99, slugs: ['row'])
          ..plan('other', ' legs ', slugs: ['squat', 'row'], kg: 99)
          ..workout('w1', plan: 'p')
          ..workout('w2', plan: 'other'),
      );
      await add();
      expect(await harness.rows('WorkoutTemplate'), hasLength(2));
      expect((await one('Workout', "id = 'w1'"))['templateId'], 'p');
      expect((await one('Workout', "id = 'w2'"))['templateId'], 'own');
    });
  });

  group('P3', () {
    test('plans of one name with other exercises stay both', () async {
      await harness.phoneHas(Data()..plan('p', 'Push', slugs: ['row']));
      await harness.pick(
        Data()
          ..plan('b', 'Push', slugs: ['squat'])
          ..workout('w', plan: 'b'),
      );
      await add();
      expect(await harness.rows('WorkoutTemplate'), hasLength(2));
      expect((await one('Workout', "id = 'w'"))['templateId'], 'b');
    });
  });

  group('P4', () {
    RandomPair withReadyMade() => [
      for (var seed = 0; seed < 100; seed++) RandomPair(seed),
    ].firstWhere((pair) => pair.readyMade.length == 2);

    test('an untouched ready-made plan makes way and comes back', () async {
      final phone = Data();
      final source = withReadyMade().phone;
      for (final table in ['WorkoutTemplate', 'WorkoutExercise']) {
        phone[table].addAll([
          for (final row in source[table])
            if ('${row['id']}'.startsWith('ready')) row,
        ]);
      }
      phone['WorkoutSet'].addAll([
        for (final row in source['WorkoutSet'])
          if ('${row['id']}'.startsWith('ready')) row,
      ]);
      phone.workout('w1', plan: 'ready1');
      await harness.phoneHas(phone);
      final names = [for (final row in phone['WorkoutTemplate']) row['name']];
      await harness.pick(
        Data()
          ..plan('b0', '${names[0]}', slugs: ['squat'])
          ..plan('b1', '${names[1]}', slugs: ['squat']),
      );
      final before = await harness.dump();

      final added = await add(
        except: (table, row) => row.contains('|id=ready0'),
      );

      expect(
        {for (final row in await harness.rows('WorkoutTemplate')) row['id']},
        // A workout was started from the second one.
        {'ready1', 'b0', 'b1'},
      );
      expect(
        await harness.rows('WorkoutExercise', "id LIKE 'ready0%'"),
        isEmpty,
      );
      expect(await harness.rows('WorkoutSet', "id LIKE 'ready0%'"), isEmpty);
      await harness.service.takeBack(added);
      expect(await harness.dump(), before);
    });
  });

  group('P5', () {
    test('plans go to the end of their folder', () async {
      await harness.phoneHas(
        Data()
          ..folder('f', 'Gym')
          ..plan('p', 'One', folder: 'f', place: 3),
      );
      await harness.pick(
        Data()
          ..folder('g', 'gym')
          ..folder('t', 'Travel')
          ..plan('b1', 'Two', folder: 'g')
          ..plan('b2', 'Three', folder: 't')
          ..plan('b3', 'Four', folder: 'gone'),
      );
      await add();
      expect(
        {
          for (final row in await harness.rows('WorkoutTemplate'))
            row['id']: (row['folderId'], row['orderIndex']),
        },
        {'p': ('f', 3), 'b1': ('f', 4), 'b2': ('t', 0), 'b3': (null, 0)},
      );
      expect(await harness.rows('WorkoutFolder'), hasLength(2));
    });
  });

  group('E1', () {
    test('a bundled exercise stays, also how its bar is loaded', () async {
      await harness.phoneHas(Data()..exercise('squat', 'Squat', own: false));
      final backup = Data()
        ..exercise('squat', 'Back squat', own: false)
        ..workout('w', slugs: ['squat']);
      backup.add('GymMachine', {
        'gymId': 'main',
        'exerciseSlug': 'squat',
        'loadsPlates': 1,
      });
      await harness.pick(backup);
      await add();
      expect(await harness.rows('GymMachine'), isEmpty);
    });
  });

  group('E2', () {
    test('own exercises are matched by what they are called', () async {
      await harness.phoneHas(
        Data()
          ..exercise('custom-sled', 'Sled')
          ..exercise('custom-exercise', 'Тяга')
          ..exercise('custom-row-2', 'Row'),
      );
      await harness.pick(
        Data()
          ..exercise('custom-sled', ' sled ')
          ..exercise('custom-exercise', 'Жим')
          ..exercise('custom-row', 'Row')
          ..plan('p', 'P', slugs: ['custom-row', 'custom-exercise'])
          ..workout('w', slugs: ['custom-sled', 'custom-exercise'])
          ..switched(1, 'w', 'custom-row', 'custom-exercise'),
      );
      await add();

      final press = await one('Exercise', "name = 'Жим'");
      expect(press['slug'], isNot('custom-exercise'));
      expect(await harness.rows('Exercise'), hasLength(4));
      Future<List<Object?>> slugs(String where) async => [
        for (final row in await harness.rows('WorkoutExercise', where))
          row['exerciseSlug'],
      ];
      expect(await slugs("workoutId = 'w'"), ['custom-sled', press['slug']]);
      expect(await slugs("workoutTemplateId = 'p'"), [
        'custom-row-2',
        press['slug'],
      ]);
      final switched = await one('ExerciseSwitch', '1');
      expect(switched['fromSlug'], 'custom-row-2');
      expect(switched['toSlug'], press['slug']);
    });
  });

  group('E3', () {
    test('an exercise that was deleted on the phone stays so', () async {
      await harness.phoneHas(
        Data()..exercise('custom-a', 'Sled', deleted: true),
      );
      await harness.pick(
        Data()
          ..exercise('custom-a', 'Sled')
          ..exercise('custom-b', 'Rope', deleted: true)
          ..workout('w', slugs: ['custom-a', 'custom-b']),
      );
      await add();
      expect(
        {
          for (final row in await harness.rows('Exercise'))
            row['name']: row['isArchived'],
        },
        {'Sled': 1, 'Rope': 1},
      );
    });
  });

  group('E4', () {
    test('a picture never takes the place of one of the phone', () async {
      await harness.phoneHas(Data()..exercise('a', 'A', image: 'same.png'));
      harness
        ..phonePicture('same.png', [1])
        ..phonePicture('equal.png', [5])
        ..phonePicture('same-2.png', [9]);
      final before = await harness.dump();
      final pictures = harness.pictures();
      await harness.pick(
        Data()
          ..exercise('b', 'B', image: 'same.png')
          ..plan('p', 'P', cover: 'equal.png')
          ..workout('w', cover: 'new.jpg')
          ..workout('x', cover: 'missing.jpg'),
        pictures: {
          'same.png': [2],
          'equal.png': [5],
          'new.jpg': [3],
          'unused.jpg': [4],
        },
      );

      final added = await add();

      expect(harness.pictures(), {
        'same.png': [1],
        'equal.png': [5],
        'same-2.png': [9],
        'same-3.png': [2],
        'new.jpg': [3],
      });
      expect((await one('Exercise', "slug = 'b'"))['image'], 'same-3.png');
      expect(
        (await one('WorkoutTemplate', "id = 'p'"))['coverImage'],
        'equal.png',
      );
      await harness.service.takeBack(added);
      expect(harness.pictures(), pictures);
      expect(await harness.dump(), before);
    });
  });

  group('E4 with a file that is gone', () {
    test('a row of the phone does not show another picture', () async {
      await harness.phoneHas(Data()..exercise('a', 'A', image: 'gone.png'));
      await harness.pick(
        Data()..exercise('b', 'B', image: 'gone.png'),
        pictures: {
          'gone.png': [2],
        },
      );
      final added = await add();
      expect(harness.pictures(), {
        'gone-2.png': [2],
      });
      await harness.service.takeBack(added);
      expect(harness.pictures(), isEmpty);
    });
  });

  group('B1', () {
    test('one body weight a day, that of the phone', () async {
      await harness.phoneHas(Data()..weight('a', DateTime(2026, 3, 4, 7), 80));
      await harness.pick(
        Data(user: 'other')
          ..weight('b', DateTime(2026, 3, 4, 21), 70, user: 'other')
          ..weight('c', DateTime(2026, 3, 5, 21), 71, user: 'other'),
      );
      await add();
      expect(
        [for (final row in await harness.rows('WeightEntry')) row['value']],
        [80, 71],
      );
      expect((await one('WeightEntry', "id = 'c'"))['userDataId'], 'me');
    });
  });

  group('U1', () {
    test('the profile and its settings stay', () async {
      await harness.phoneHas(Data()..workout('mine'));
      final backup = Data(user: 'other', restSeconds: 45)..workout('w');
      backup['UserData'].single
        ..['units'] = 'imperial'
        ..['name'] = 'Other';
      await harness.pick(backup);
      await add();
      final user = await one('UserData', '1');
      expect(
        (user['id'], user['units'], user['restSeconds']),
        ('me', 'metric', 120),
      );
      expect(
        (await one('WorkoutSet', "id = 'w-e0-s0'"))['actualWeight'],
        60,
        reason: 'stored in kg on both sides',
      );
    });
  });

  group('D1 and I1', () {
    test('what was deleted since comes back, once', () async {
      final phone = Data()..workout('mine');
      await harness.phoneHas(phone);
      await harness.pick(
        Data()
          ..workout('mine')
          ..workout('deleted'),
      );
      final picked = (await harness.service.openBackup())!;
      expect(picked.contents.onlyInBackup, 1);
      await picked.add();
      await picked.close();
      final once = await harness.dump();
      final again = (await harness.service.openBackup())!;
      expect(again.contents.hasNothingNew, isTrue);
      await again.add();
      await again.close();
      expect(await harness.dump(), once);
    });
  });

  group('taking it back', () {
    test('keeps a set that was logged in between, and its plan', () async {
      await harness.phoneHas(Data()..workout('run', status: 1));
      await harness.pick(
        Data()
          ..exercise('custom-a', 'Sled')
          ..plan('p', 'Push', slugs: ['custom-a'])
          ..plan('q', 'Pull')
          ..workout('w', plan: 'p'),
      );
      final added = await add();
      final db = await harness.database;
      await harness.insertAll(
        db,
        (Data.empty()..workout('new', plan: 'p', status: 1)).rows,
      );
      await db.update(
        'WorkoutSet',
        {'actualReps': 12},
        where: 'id = ?',
        whereArgs: ['run-e0-s1'],
      );

      await harness.service.takeBack(added);

      expect((await one('WorkoutSet', "id = 'run-e0-s1'"))['actualReps'], 12);
      expect(
        {for (final row in await harness.rows('Workout')) row['id']},
        {'run', 'new'},
      );
      expect((await one('WorkoutTemplate', '1'))['id'], 'p');
      expect((await one('Exercise', '1'))['slug'], 'custom-a');
    });

    test('tells which body weights go before they do', () async {
      await harness.phoneHas(Data()..workout('w'));
      await harness.pick(Data()..weight('health:1', DateTime(2026, 3, 4), 80));
      final added = await add();
      final told = <String>[];
      await harness.service.takeBack(
        added,
        onWeightsGone: (ids) async => told.addAll(ids),
      );
      expect(told, ['health:1']);
      expect(await harness.rows('WeightEntry'), isEmpty);
    });

    test('changes nothing if it fails', () async {
      await harness.phoneHas(Data()..workout('mine'));
      await harness.pick(
        Data()..workout('w', cover: 'a.jpg'),
        pictures: {
          'a.jpg': [1],
        },
      );
      final added = await add();
      final db = await harness.database;
      final before = await harness.dump();
      await db.execute(
        'CREATE TRIGGER stop BEFORE DELETE ON Workout '
        "BEGIN SELECT RAISE(ABORT, 'no'); END",
      );
      await expectLater(harness.service.takeBack(added), throwsException);
      expect(await harness.dump(), before);
      expect(harness.pictures().keys, ['a.jpg']);
      await db.execute('DROP TRIGGER stop');
      await harness.service.takeBack(added);
      expect(harness.pictures(), isEmpty);
    });
  });

  group('a failure leaves everything as it was', () {
    late Dump before;
    late Map<String, List<int>> pictures;

    setUp(() async {
      await harness.phoneHas(
        Data()
          ..workout('mine', cover: 'a.jpg')
          ..workout('run', status: 1),
      );
      harness.phonePicture('a.jpg', [1]);
      final backup = Data()..exercise('custom-a', 'Sled', image: 'a.jpg');
      for (var i = 0; i < 300; i++) {
        backup.workout('w$i', cover: 'c$i.jpg', slugs: ['custom-a', 'squat']);
      }
      await harness.pick(
        backup,
        pictures: {
          'a.jpg': [2],
          for (var i = 0; i < 5; i++) 'c$i.jpg': [i],
        },
      );
      before = await harness.dump();
      pictures = harness.pictures();
    });

    Future<void> fails(Matcher error) async {
      final picked = (await harness.service.openBackup())!;
      await expectLater(picked.add(), throwsA(error));
      await picked.close();
      expect(await harness.dump(), before);
      expect(harness.pictures(), pictures);
      expect(
        harness.extraFiles.difference({'workout_tracker.db.good'}),
        isEmpty,
      );
    }

    test('when a row is refused in the middle', () async {
      final db = await harness.database;
      await db.execute(
        'CREATE TRIGGER stop BEFORE INSERT ON WorkoutSet '
        "WHEN NEW.id = 'w299-e1-s1' "
        "BEGIN SELECT RAISE(ABORT, 'no'); END",
      );
      await fails(isA<DatabaseException>());
      await db.execute('DROP TRIGGER stop');
      final picked = (await harness.service.openBackup())!;
      await picked.add();
      await picked.close();
      expect(await harness.rows('Workout'), hasLength(302));
    });

    test('when a row is lost on the way', () async {
      final db = await harness.database;
      await db.execute(
        'CREATE TRIGGER lose BEFORE INSERT ON WorkoutSet '
        "WHEN NEW.id = 'w299-e1-s1' BEGIN SELECT RAISE(IGNORE); END",
      );
      await fails(isA<StateError>());
    });

    test('when a row of the phone goes with it', () async {
      final db = await harness.database;
      await db.execute(
        'CREATE TRIGGER lose AFTER INSERT ON Workout WHEN NEW.id = \'w7\' '
        "BEGIN DELETE FROM Workout WHERE id = 'mine'; END",
      );
      await fails(isA<StateError>());
    });

    test('when an added row is torn from its workout', () async {
      final db = await harness.database;
      await db.execute(
        'CREATE TRIGGER tear AFTER INSERT ON WorkoutExercise '
        "WHEN NEW.id = 'w7-e0' BEGIN "
        "UPDATE WorkoutExercise SET workoutId = 'x' WHERE id = 'w7-e0'; END",
      );
      await fails(isA<StateError>());
    });

    test('when the disk is full', () async {
      final db = await harness.database;
      final pages = (await db.rawQuery(
        'PRAGMA page_count',
      )).single.values.single!;
      await db.rawQuery('PRAGMA max_page_count = ${(pages as int) + 3}');
      await fails(isA<DatabaseException>());
    });

    test('when a picture cannot be placed', () async {
      harness.onStep = () {
        // Another file takes the name after it was looked at.
        final file = harness.picture('c4.jpg');
        if (!file.existsSync() && harness.pictures().length == 3) {
          harness.phonePicture('c4.jpg', [99]);
          pictures = {
            ...pictures,
            'c4.jpg': [99],
          };
        }
      };
      await fails(isA<StateError>());
    });

    test('when no copy of the data could be made', () async {
      Directory('${harness.live}.check').createSync();
      final picked = (await harness.service.openBackup())!;
      await expectLater(picked.add(), throwsStateError);
      await picked.close();
      Directory('${harness.live}.check').deleteSync();
      expect(await harness.dump(), before);
      expect(harness.pictures(), pictures);
    });
  });

  test('a phone that changed since is compared again', () async {
    await harness.phoneHas(Data()..workout('mine'));
    await harness.pick(
      Data()
        ..workout('a')
        ..workout('b'),
    );
    final picked = (await harness.service.openBackup())!;
    final db = await harness.database;
    await harness.insertAll(db, (Data.empty()..workout('a')).rows);
    final before = await harness.dump();

    await expectLater(picked.add(), throwsA(isA<PhoneChangedException>()));
    expect(await harness.dump(), before);
    expect(picked.contents.onlyInBackup, 1);
    await picked.add();
    await picked.close();
    expect(await harness.rows('Workout'), hasLength(3));
  });

  test('the copy for a lost database holds the data from before', () async {
    await harness.phoneHas(Data()..workout('mine'));
    await harness.pick(Data()..workout('w'));
    final before = await harness.dump();
    await add();
    final copy = await openDatabase(
      '${harness.live}.good',
      singleInstance: false,
    );
    expect(await harness.dump(copy), before);
    await copy.close();
  });

  test('2000 workouts are compared and added in good time', () async {
    final phone = Data();
    final backup = Data()..exercise('custom-a', 'Sled');
    for (var i = 0; i < 2000; i++) {
      final at = DateTime(2020).add(Duration(days: i));
      const slugs = ['squat', 'row', 'press', 'curl', 'custom-a', 'dip'];
      backup
        ..workout('w$i', slugs: slugs, at: at)
        ..weight('k$i', at, 80);
      if (i.isEven && i < 1000) phone.workout('w$i', slugs: slugs, at: at);
    }
    await harness.phoneHas(phone);
    await harness.pick(backup);

    final compare = Stopwatch()..start();
    final picked = (await harness.service.openBackup())!;
    compare.stop();
    expect(picked.contents.onlyInBackup, 1500);
    expect(picked.contents.inBoth, 500);
    final adding = Stopwatch()..start();
    final added = await picked.add();
    adding.stop();
    await picked.close();
    expect(await harness.rows('WorkoutSet'), hasLength(24000));
    final undo = Stopwatch()..start();
    await harness.service.takeBack(added);
    undo.stop();
    expect(await harness.rows('Workout'), hasLength(500));
    // ignore: avoid_print
    print(
      '2000 workouts with 24000 sets: compared in '
      '${compare.elapsedMilliseconds} ms, added in '
      '${adding.elapsedMilliseconds} ms, taken back in '
      '${undo.elapsedMilliseconds} ms',
    );
    expect(compare.elapsed + adding.elapsed, lessThan(_limit));
  });

  test('only rows that the backup lacks itself may name nothing', () async {
    await harness.phoneHas(Data()..workout('mine'));
    final db = await DatabaseHelper().database;
    final phone = await readRows(db);
    final backup = (Data()..workout('w')).rows;
    final plan = planMerge(phone: phone, backup: backup);
    // A plan that forgot that the exercise is missing.
    final wrong = MergePlan(
      added: plan.added,
      madeWay: plan.madeWay,
      earlier: plan.earlier,
      unknownSlugs: const {},
      contents: plan.contents,
    );
    final path = await harness.pick(Data()..workout('w'));
    final before = await harness.dump();
    await expectLater(
      BackupMerge(
        database: db,
        files: harness.files,
      ).add(wrong, backup: backup, staged: path),
      throwsStateError,
    );
    expect(await harness.dump(), before);
  });
}

/// Far more than it takes, as other work can run on the computer.
const _limit = Duration(seconds: 30);
