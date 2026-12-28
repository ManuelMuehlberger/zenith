import 'package:zenith/services/redesign_migration.dart';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:zenith/services/database_helper.dart';
import 'package:zenith/services/export_import_service.dart';

import '../helpers/test_database.dart';
import '../helpers/version18.dart';

const _tables = [
  'UserData',
  'WeightEntry',
  'WorkoutFolder',
  'WorkoutTemplate',
  'Workout',
  'WorkoutExercise',
  'WorkoutSet',
  'WorkoutAchievement',
];

const _benchPress = {
  'slug': 'bench-press',
  'name': 'Bench Press',
  'primaryMuscleGroup': 'Chest',
};

Future<void> _folder(
  Database db,
  String id, {
  String? parent,
  int? order,
  int depth = 0,
}) => db.insert('WorkoutFolder', {
  'id': id,
  'name': id,
  'parentFolderId': parent,
  'depth': depth,
  'orderIndex': order,
});

Future<void> _template(
  Database db,
  String id, {
  String? folder,
  int? order,
}) async {
  await db.insert('WorkoutTemplate', {
    'id': id,
    'name': id,
    'folderId': folder,
    'orderIndex': order,
  });
  await db.insert('WorkoutExercise', {
    'id': 'exercise-$id',
    'workoutTemplateId': id,
    'exerciseSlug': 'bench-press',
  });
  await db.insert('WorkoutSet', {
    'id': 'set-$id',
    'workoutExerciseId': 'exercise-$id',
    'setIndex': 0,
    'targetReps': 8,
  });
}

Future<void> _workout(
  Database db,
  String id, {
  String? name,
  String? templateId,
  String? folder,
  required int day,
}) async {
  await db.insert('Workout', {
    'id': id,
    'name': name ?? id,
    'templateId': templateId,
    'folderId': folder,
    'status': 2,
    'startedAt': DateTime(2026, 1, day).toIso8601String(),
  });
  await db.insert('WorkoutExercise', {
    'id': 'exercise-$id',
    'workoutId': id,
    'exerciseSlug': 'bench-press',
  });
  await db.insert('WorkoutSet', {
    'id': 'set-$id',
    'workoutExerciseId': 'exercise-$id',
    'setIndex': 0,
    'isCompleted': 1,
  });
  await db.insert('WorkoutAchievement', {
    'id': 'award-$id',
    'workoutId': id,
    'ruleId': 'rule',
    'type': 'type',
    'title': 'title',
    'reason': 'reason',
    'earnedAt': DateTime(2026, 1, day).toIso8601String(),
    'metricsJson': '{}',
  });
}

/// Folders three levels deep, an orphan, two circles and an empty one, with
/// workouts and history in them.
Future<void> _fillFolders(Database db) async {
  await db.insert('UserData', {
    'id': 'user',
    'name': 'Test',
    'birthdate': '1990-01-01',
    'gender': 'male',
    'createdAt': '2026-01-01',
  });
  await db.insert('WeightEntry', {
    'id': 'weight',
    'userDataId': 'user',
    'timestamp': '2026-01-01',
    'value': 80.0,
  });
  await _folder(db, 'second', order: 1);
  await _folder(db, 'first', order: 0);
  await _folder(db, 'childB', parent: 'first', order: 1, depth: 1);
  await _folder(db, 'childA', parent: 'first', order: 0, depth: 1);
  await _folder(db, 'leaf', parent: 'childA', depth: 2);
  await _folder(db, 'emptyChild', parent: 'second', depth: 1);
  await _folder(db, 'empty', order: 2);
  await _folder(db, 'orphan', parent: 'gone', order: 0, depth: 1);
  await _folder(db, 'underOrphan', parent: 'orphan', depth: 2);
  await _folder(db, 'loopA', parent: 'loopB', order: 1);
  await _folder(db, 'loopB', parent: 'loopA', order: 2);
  await _folder(db, 'underLoop', parent: 'loopB');
  await _folder(db, 'self', parent: 'self', order: 3);

  // Unfiled, then folder by folder, each in the order it is shown.
  await _template(db, 'loose2', order: 1);
  await _template(db, 'loose1', order: 0);
  await _template(db, 'inLeaf', folder: 'leaf', order: 0);
  await _template(db, 'inChildB', folder: 'childB', order: 0);
  await _template(db, 'inChildA', folder: 'childA', order: 0);
  await _template(db, 'inFirst2', folder: 'first', order: 1);
  await _template(db, 'inFirst1', folder: 'first', order: 0);
  await _template(db, 'inSecond', folder: 'second', order: 0);
  await _template(db, 'inUnderOrphan', folder: 'underOrphan', order: 0);
  await _template(db, 'inOrphan', folder: 'orphan', order: 0);
  await _template(db, 'inUnderLoop', folder: 'underLoop', order: 0);
  await _template(db, 'inSelf', folder: 'self', order: 0);
  await _template(db, 'lost', folder: 'gone', order: 0);

  await _workout(db, 'done', templateId: 'inLeaf', folder: 'leaf', day: 1);
  await _workout(db, 'free', folder: 'gone', day: 2);
}

Future<Database> _upgraded() => DatabaseHelper().database;

Future<Map<String, List<Map<String, Object?>>>> _dump(Database db) async => {
  for (final table in _tables) table: await db.query(table, orderBy: 'id'),
};

Future<Map<String, String?>> _column(
  Database db,
  String table,
  String column,
) async => {
  for (final row in await db.query(table))
    row['id']! as String: row[column] as String?,
};

Future<Map<String, String>> _covers(Database db, String table) async => {
  for (final row in await db.query(table))
    row['id']! as String: '${row['coverStyle']} ${row['coverColor']}',
};

Future<List<String>> _templatesIn(Database db, String? folderId) async => [
  for (final row in await db.query(
    'WorkoutTemplate',
    where: folderId == null ? 'folderId IS NULL' : 'folderId = ?',
    whereArgs: [?folderId],
    orderBy: 'orderIndex, rowid',
  ))
    row['id']! as String,
];

void main() {
  useTestDatabase();

  Future<String> livePath() => DatabaseHelper().databasePath;

  test('a new and an upgraded database hold cover pictures', () async {
    final db = await DatabaseHelper().database;

    for (final table in ['WorkoutTemplate', 'Workout']) {
      final columns = await db.rawQuery('PRAGMA table_info($table)');
      expect(columns.map((c) => c['name']), contains('coverImage'));
    }
  });

  group('folders', () {
    setUp(() async => createVersion18(await livePath(), _fillFolders));

    test('lose no row', () async {
      final before = await openDatabase(
        await livePath(),
        singleInstance: false,
      );
      final expected = {
        for (final MapEntry(:key, :value) in (await _dump(before)).entries)
          if (key != 'WorkoutFolder') key: value.length,
      };
      await before.close();

      final after = await _dump(await _upgraded());

      for (final MapEntry(:key, :value) in expected.entries) {
        expect(after[key], hasLength(value), reason: key);
      }
    });

    test('are one level deep', () async {
      final db = await _upgraded();

      final folders = await db.query('WorkoutFolder', orderBy: 'orderIndex');
      expect(folders.map((f) => f['id']), [
        'first',
        'second',
        'empty',
        'orphan',
        'loopA',
        'loopB',
        'self',
      ]);
      expect(folders.map((f) => f['depth']).toSet(), {0});
    });

    test('keep their workouts in the order they were shown', () async {
      final db = await _upgraded();

      expect(await _templatesIn(db, null), ['loose1', 'loose2', 'lost']);
      expect(await _templatesIn(db, 'first'), [
        'inFirst1',
        'inFirst2',
        'inChildA',
        'inLeaf',
        'inChildB',
      ]);
      expect(await _templatesIn(db, 'second'), ['inSecond']);
      expect(await _templatesIn(db, 'orphan'), ['inOrphan', 'inUnderOrphan']);
      expect(await _templatesIn(db, 'loopB'), ['inUnderLoop']);
      expect(await _templatesIn(db, 'self'), ['inSelf']);
      expect(await _column(db, 'Workout', 'folderId'), {
        'done': 'first',
        'free': null,
      });
    });

    test('a second upgrade changes nothing', () async {
      final db = await _upgraded();
      await db.update('UserData', {'figure': 'female', 'weeklyGoal': 5});
      final first = await _dump(db);
      await db.setVersion(20);
      await DatabaseHelper().close();

      expect(await _dump(await _upgraded()), first);
    });

    test('a failed upgrade leaves the old database as it was', () async {
      final path = await livePath();
      var db = await openDatabase(path, singleInstance: false);
      await db.execute('''
        CREATE TRIGGER refuse BEFORE UPDATE ON Workout
        BEGIN SELECT RAISE(ABORT, 'write refused by test'); END''');
      final before = await _dump(db);
      await db.close();

      await expectLater(_upgraded(), throwsA(isA<DatabaseException>()));

      db = await openDatabase(path, singleInstance: false);
      expect(await db.getVersion(), 18);
      expect(await _dump(db), before);
      await db.close();
    });
  });

  group('covers', () {
    test('rotate through the workouts in list order', () async {
      await createVersion18(await livePath(), (db) async {
        await _folder(db, 'b', order: 1);
        await _folder(db, 'a', order: 0);
        await _template(db, 't5', folder: 'b', order: 0);
        await _template(db, 't3', folder: 'a', order: 0);
        await _template(db, 't4', folder: 'a', order: 0);
        await _template(db, 't1', order: null);
        await _template(db, 't2', order: 0);
        await _template(db, 't6', folder: 'b', order: 1);
      });

      expect(await _covers(await _upgraded(), 'WorkoutTemplate'), {
        't1': 'mosaic orange',
        't2': 'horizon peach',
        't3': 'rings steel',
        't4': 'bloom night',
        't5': 'thread white',
        't6': 'braid orange',
      });
    });

    test('are copied from the template or shared by name', () async {
      await createVersion18(await livePath(), (db) async {
        await _template(db, 'push', order: 0);
        await _template(db, 'pull', order: 1);
        await _workout(db, 'w1', name: 'Run', day: 1);
        await _workout(db, 'w2', templateId: 'pull', day: 2);
        await _workout(db, 'w3', name: 'Legs', templateId: 'deleted', day: 3);
        await _workout(db, 'w4', name: 'Run', day: 4);
        // Started again from a past workout, which the old home screen did.
        await _workout(db, 'w5', name: 'Pull', templateId: 'w2', day: 5);
        await _workout(db, 'w6', name: 'Pull', templateId: 'w5', day: 6);
        await _workout(db, 'w7', name: 'Legs', day: 7);
      });

      expect(await _covers(await _upgraded(), 'Workout'), {
        'w1': 'rings steel',
        'w2': 'horizon peach',
        'w3': 'bloom night',
        'w4': 'rings steel',
        'w5': 'horizon peach',
        'w6': 'horizon peach',
        'w7': 'bloom night',
      });
    });
  });

  group('profile', () {
    for (final (gender, figure) in [
      ('male', 'male'),
      ('female', 'female'),
      ('ratherNotSay', 'female'),
    ]) {
      test('of gender $gender gets the $figure figure and defaults', () async {
        await createVersion18(await livePath(), (db) async {
          await db.insert('UserData', {
            'id': 'user',
            'name': 'Test',
            'birthdate': '1990-01-01',
            'gender': gender,
            'createdAt': '2026-01-01',
          });
        });

        final row = (await (await _upgraded()).query('UserData')).single;

        expect(row['figure'], figure);
        expect(row['weeklyGoal'], 3);
        expect(row['restSeconds'], 120);
        expect(row['vibrate'], 1);
        expect(row, isNot(contains('gender')));
        expect(row, isNot(contains('birthdate')));
      });
    }
  });

  group('the columns of the old app', () {
    /// Every column that only the old app used has a value.
    Future<void> fillOldColumns(Database db) async {
      await _fillFolders(db);
      await db.insert('Exercise', _benchPress);
      await db.update('UserData', {'theme': 'light'});
      for (final table in ['WorkoutTemplate', 'Workout']) {
        await db.update(table, {'iconCodePoint': 57, 'colorValue': 99});
      }
      await db.insert('Exercise', {
        'slug': 'own',
        'name': 'Own',
        'primaryMuscleGroup': 'Chest',
        'isCustom': 1,
      });
    }

    const old = {
      'birthdate',
      'gender',
      'theme',
      'parentFolderId',
      'iconCodePoint',
      'colorValue',
    };

    // What versions 22, 23, 25 and 26 add is not compared.
    const added = {
      'restTimer',
      'plateColours',
      'platesOffKg',
      'platesOffLb',
      'dumbbellsKg',
      'restSound',
      'dumbbellsLb',
      'loadsPlates',
      'coverImage',
      'kind',
      'weightWay',
      'topReps',
      'startReps',
      'startWeight',
      'changedReps',
      'changedWeight',
    };

    Map<String, Object?> kept(Map<String, Object?> row) => {
      for (final MapEntry(:key, :value) in row.entries)
        if (!old.contains(key) && !added.contains(key)) key: value,
    };

    Future<Map<String, List<Map<String, Object?>>>> contents(
      Database db,
    ) async => {
      for (final table in [..._tables, 'Exercise', 'MuscleGroup'])
        table: [
          for (final row in await db.rawQuery(
            'SELECT rowid AS position, * FROM $table ORDER BY rowid',
          ))
            kept(row),
        ],
    };

    Future<T> onFile<T>(Future<T> Function(Database db) action) async {
      final db = await openDatabase(await livePath(), singleInstance: false);
      final result = await action(db);
      await db.close();
      return result;
    }

    Future<void> expectSound(Database db) async {
      expect(await db.getVersion(), DatabaseHelper.schemaVersion);
      expect(await db.rawQuery('PRAGMA foreign_key_check'), isEmpty);
      for (final table in _tables) {
        for (final row in await db.query(table)) {
          expect(row.keys.toSet().intersection(old), isEmpty, reason: table);
        }
      }
    }

    test('are removed from version 20 without changing a row', () async {
      await createVersion20(await livePath(), fillOldColumns);
      final before = await onFile(contents);

      final db = await _upgraded();

      await expectSound(db);
      // The seed may add exercises, so the old ones have to be among them.
      final after = await contents(db);
      for (final table in _tables) {
        expect(after[table], before[table], reason: table);
      }
      // Version 28 brings the bundled exercises up to date, own ones stay.
      List<Object?> own(List<Map<String, Object?>> rows) => [
        for (final row in rows)
          if (row['isCustom'] == 1) row,
      ];
      expect(own(after['Exercise']!), own(before['Exercise']!));
      expect({
        for (final row in after['Exercise']!) row['slug'],
      }, containsAll([for (final row in before['Exercise']!) row['slug']]));
      expect(after['MuscleGroup'], containsAll(before['MuscleGroup']!));
    });

    test('are removed from version 18 without losing a row', () async {
      await createVersion18(await livePath(), fillOldColumns);
      final before = await onFile(contents);

      final db = await _upgraded();

      await expectSound(db);
      final after = await contents(db);
      for (final table in _tables) {
        // Version 19 merged the nested folders.
        if (table != 'WorkoutFolder') {
          expect(
            after[table]!.map((row) => row['id']).toSet(),
            before[table]!.map((row) => row['id']).toSet(),
            reason: table,
          );
        }
      }
      expect(after['WeightEntry'], before['WeightEntry']);
      expect(after['WorkoutSet'], before['WorkoutSet']);
      expect(after['WorkoutExercise'], before['WorkoutExercise']);
      expect(after['WorkoutAchievement'], before['WorkoutAchievement']);
    });

    test('a workout of a folder that is gone has no folder', () async {
      await createVersion20(await livePath());
      await onFile((db) async {
        await db.insert('Exercise', _benchPress);
        await _workout(db, 'free', folder: 'deleted', day: 1);
      });

      final db = await _upgraded();

      await expectSound(db);
      expect(await _column(db, 'Workout', 'folderId'), {'free': null});
      expect(await countRows('WorkoutSet'), 1);
    });

    test('stay when the upgrade fails, and every row with them', () async {
      await createVersion20(await livePath(), fillOldColumns);
      // In the way of the last table, after the others were built again.
      await onFile((db) => db.execute('CREATE TABLE WorkoutCopy (a)'));
      Future<Object> everything(Database db) async => [
        await db.query('sqlite_master', columns: ['sql'], orderBy: 'name'),
        await _dump(db),
      ];
      final before = await onFile(everything);

      await expectLater(_upgraded(), throwsA(isA<DatabaseException>()));

      expect(await onFile((db) => db.getVersion()), 20);
      expect(await onFile(everything), before);
    });

    test('are removed from an imported version 20 backup', () async {
      await _upgraded();
      final backup = '${await livePath()}.picked';
      await createVersion20(backup, fillOldColumns);
      final service = ExportImportService.withDependencies(
        databaseHelper: DatabaseHelper(),
        pickFile: ({required type}) async => _PickedFile(backup),
        reloadServices: () async {},
      );

      expect(await service.importData(), isTrue);

      await expectSound(await _upgraded());
      expect(await countRows('Workout'), 2);
      expect(await countRows('WorkoutSet'), 15);
      expect(await countRows('Exercise', "slug = 'own'"), 1);
    });
  });

  test('a new database and an upgraded one have the same schema', () async {
    Future<Map<String, Object>> schema(Database db) async {
      final rows = await db.rawQuery(
        "SELECT type, name FROM sqlite_master WHERE name NOT LIKE 'sqlite_%'",
      );
      return {
        for (final row in rows)
          row['name']! as String: row['type'] == 'table'
              ? [
                  for (final column in await db.rawQuery(
                    'PRAGMA table_info(${row['name']})',
                  ))
                    '${column['name']} ${column['type']} ${column['pk']} '
                        '${column['notnull']} ${column['dflt_value']}',
                  ...[
                    for (final key in await db.rawQuery(
                      'PRAGMA foreign_key_list(${row['name']})',
                    ))
                      '${key['from']} ${key['table']} ${key['on_delete']}',
                  ]..sort(),
                ]
              : row['type']!,
      };
    }

    final fresh = await schema(await _upgraded());
    for (final create in [createVersion18, createVersion20]) {
      await DatabaseHelper().close();
      File(await livePath()).deleteSync();
      await create(await livePath());

      expect(await schema(await _upgraded()), fresh);
    }
  });

  test('an imported version 18 backup is upgraded', () async {
    await _upgraded();
    final backup = '${await livePath()}.picked';
    await createVersion18(backup, _fillFolders);
    final service = ExportImportService.withDependencies(
      databaseHelper: DatabaseHelper(),
      pickFile: ({required type}) async => _PickedFile(backup),
      reloadServices: () async {},
    );

    expect(await service.importData(), isTrue);

    final db = await _upgraded();
    expect(await db.getVersion(), DatabaseHelper.schemaVersion);
    expect(await countRows('Workout'), 2);
    expect(await countRows('WorkoutTemplate', 'coverStyle IS NULL'), 0);
    expect(
      (await db.query('WorkoutFolder')).first,
      isNot(contains('parentFolderId')),
    );
  });

  Future<void> expectRunningColumns(Database db) async {
    expect(await db.getVersion(), DatabaseHelper.schemaVersion);
    final marked = await db.query('Exercise', where: 'loadsPlates = 1');
    expect({for (final row in marked) row['slug']}, contains('leg-press'));
    expect(await countRows('PlanDraft'), 0);
  }

  test('version 21 gets the new columns and keeps data', () async {
    final path = await DatabaseHelper().databasePath;
    await createVersion18(path);
    final old = await openDatabase(path, singleInstance: false);
    await RedesignMigration.run(old);
    await RedesignMigration.removeOldColumns(old);
    await old.insert('UserData', {
      'id': 'u',
      'name': 'Alex',
      'createdAt': '2026-01-01T00:00:00.000',
    });
    await old.insert('Exercise', {
      'slug': 'leg-press',
      'name': 'Leg Press',
      'primaryMuscleGroup': 'quads',
    });
    await old.setVersion(21);
    await old.close();

    final db = await DatabaseHelper().database;

    await expectRunningColumns(db);
    final user = (await db.query('UserData')).single;
    expect((user['name'], user['restTimer']), ('Alex', 1));
    // 15 kg is off until it is switched on.
    expect((user['plateColours'], user['platesOffKg']), ('zenith', '15'));
  });

  test('version 22 gets the dumbbells of version 23 and keeps data', () async {
    final db = await DatabaseHelper().database;
    await db.insert('UserData', {
      'id': 'u',
      'name': 'Alex',
      'createdAt': '2026-01-01T00:00:00.000',
      'platesOffKg': '25',
    });
    for (final column in ['dumbbellsKg', 'dumbbellsLb']) {
      await db.execute('ALTER TABLE UserData DROP COLUMN $column');
    }

    await RedesignMigration.addDumbbellColumns(db);

    final user = (await db.query('UserData')).single;
    expect((user['name'], user['platesOffKg']), ('Alex', '25'));
    expect((user['dumbbellsKg'], user['dumbbellsLb']), ('', ''));
    // Once more changes nothing.
    await db.update('UserData', {'dumbbellsKg': '1,2,50,28.5'});
    await RedesignMigration.addDumbbellColumns(db);
    expect((await db.query('UserData')).single['dumbbellsKg'], '1,2,50,28.5');
  });

  test('a switch changed later is not overwritten', () async {
    final db = await DatabaseHelper().database;
    await expectRunningColumns(db);
    await db.update('Exercise', {'loadsPlates': 0});

    await RedesignMigration.addRunningColumns(db);

    expect(await countRows('Exercise', 'loadsPlates = 1'), 0);
  });
}

final class _PickedFile extends PlatformFile {
  _PickedFile(this.path);

  @override
  final String name = 'picked.db';

  @override
  final String? path;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
