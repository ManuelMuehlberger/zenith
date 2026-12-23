import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:zenith/services/database_helper.dart';
import 'package:zenith/services/database_repair.dart';

import '../helpers/test_database.dart';
import '../helpers/version18.dart';

void main() {
  useTestDatabase();

  /// Damages the database as [change] says and returns its path and bytes.
  Future<(String, List<int>)> damage(
    Future<void> Function(RandomAccessFile file) change,
  ) async {
    await DatabaseHelper().database;
    await DatabaseHelper().close();
    final path = await DatabaseHelper().databasePath;
    final file = await File(path).open(mode: FileMode.append);
    await change(file);
    await file.close();
    return (path, File(path).readAsBytesSync());
  }

  for (final (damaged, change)
      in <(String, Future<void> Function(RandomAccessFile))>[
        (
          'a file with a broken header',
          (file) async {
            await file.setPosition(0);
            await file.writeFrom(List.filled(100, 7));
          },
        ),
        (
          'a file that was cut off',
          (file) async => file.truncate(await file.length() ~/ 2),
        ),
      ]) {
    test('$damaged is refused and stays as it is', () async {
      final (path, bytes) = await damage(change);

      // Android deletes such a file when it is opened for writing, so the
      // read-only look has to be the one that refuses it.
      await expectLater(
        DatabaseHelper().database,
        throwsA(
          isA<DatabaseException>().having(
            (error) => '$error',
            'open',
            contains('readOnly: true'),
          ),
        ),
      );

      expect(File(path).readAsBytesSync(), bytes);
      // No copies that could fill the disk.
      expect(File(path).parent.listSync(), hasLength(1));
    });
  }

  test(
    'a file that cannot be opened for another reason is left to the open',
    () async {
      final path = await DatabaseHelper().databasePath;
      Directory(path).createSync();

      await DatabaseRepair.refuseDamaged(path);

      Directory(path).deleteSync();
    },
  );

  /// A database that version 15 wrote.
  Future<Database> version15() async {
    final path = await DatabaseHelper().databasePath;
    await createVersion18(path);
    final db = await openDatabase(path, singleInstance: false);
    await db.insert('Exercise', {
      'slug': 'bench-press',
      'name': 'Bench Press',
      'primaryMuscleGroup': 'Chest',
    });
    return db;
  }

  Future<Database> upgradeFrom15(Database db) async {
    await db.setVersion(15);
    await db.close();
    return DatabaseHelper().database;
  }

  Future<void> insertWorkout(
    Database db,
    String id, {
    required int status,
    String? startedAt,
    bool completedSet = false,
  }) async {
    await db.insert('Workout', {
      'id': id,
      'name': id,
      'status': status,
      'startedAt': startedAt,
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
      'isCompleted': completedSet ? 1 : 0,
    });
  }

  test('keeps body weights while there is no profile yet', () async {
    final db = await version15();
    await db.insert('WeightEntry', {
      'id': 'weight',
      'userDataId': 'missing',
      'timestamp': '2026-01-01',
      'value': 80.0,
    });

    await upgradeFrom15(db);

    expect(await countRows('WeightEntry'), 1);
  });

  test('removes rows whose parent is gone and keeps the rest', () async {
    final db = await version15();
    await insertWorkout(db, 'kept', status: 2);
    await insertWorkout(db, 'gone', status: 2);
    await db.delete('Workout', where: "id = 'gone'");
    await db.insert('WorkoutExercise', {
      'id': 'of-deleted-template',
      'workoutTemplateId': 'missing',
      'exerciseSlug': 'bench-press',
    });
    await db.insert('UserData', {
      'id': 'someone',
      'name': 'Alex',
      'birthdate': '2000-01-01',
      'createdAt': '2026-01-01',
    });
    await db.insert('WeightEntry', {
      'id': 'weight',
      'userDataId': 'missing',
      'timestamp': '2026-01-01',
      'value': 80.0,
    });

    await upgradeFrom15(db);

    expect(await countRows('WorkoutExercise'), 1);
    expect(await countRows('WorkoutSet', "id = 'set-kept'"), 1);
    expect(await countRows('WorkoutSet'), 1);
    expect(await countRows('WeightEntry'), 0);
  });

  test('removes replaced sessions unless sets were completed', () async {
    final db = await version15();
    await insertWorkout(db, 'empty', status: 1, startedAt: '2026-01-01');
    await insertWorkout(
      db,
      'logged',
      status: 1,
      startedAt: '2026-01-02',
      completedSet: true,
    );
    await insertWorkout(db, 'newest', status: 1, startedAt: '2026-01-03');

    final upgraded = await upgradeFrom15(db);

    final rows = await upgraded.query('Workout', orderBy: 'startedAt');
    expect(rows.map((row) => row['id']), ['logged', 'newest']);
  });

  test('version 3 databases can store template exercises again', () async {
    final db = await version15();
    await db.execute('DROP TABLE WorkoutExercise');
    await db.execute('''
      CREATE TABLE WorkoutExercise (
        id TEXT PRIMARY KEY, workoutId TEXT NOT NULL,
        exerciseSlug TEXT NOT NULL, notes TEXT, orderIndex INTEGER,
        workoutTemplateId TEXT
      )
    ''');
    await insertWorkout(db, 'old', status: 2);
    await db.insert('WorkoutTemplate', {'id': 'template', 'name': 'Push'});

    final upgraded = await upgradeFrom15(db);
    await upgraded.insert('WorkoutExercise', {
      'id': 'new',
      'workoutTemplateId': 'template',
      'exerciseSlug': 'bench-press',
    });

    expect(await countRows('WorkoutExercise', "workoutId = 'old'"), 1);
    expect(await countRows('WorkoutSet'), 1);
    expect(
      await countRows(
        'sqlite_master',
        "type = 'index' AND name LIKE 'idx_WorkoutExercise%'",
      ),
      2,
    );
  });
}
