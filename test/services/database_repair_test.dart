import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:zenith/services/database_helper.dart';

import '../helpers/test_database.dart';

void main() {
  useTestDatabase();

  /// Reopens the current database as if version 15 had written it.
  Future<Database> upgradeFrom15() async {
    await (await DatabaseHelper().database).setVersion(15);
    await DatabaseHelper().close();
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

  test('removes rows whose parent is gone and keeps the rest', () async {
    final db = await DatabaseHelper().database;
    await insertWorkout(db, 'kept', status: 2);
    await insertWorkout(db, 'gone', status: 2);
    await db.delete('Workout', where: "id = 'gone'");
    await db.insert('WorkoutExercise', {
      'id': 'of-deleted-template',
      'workoutTemplateId': 'missing',
      'exerciseSlug': 'bench-press',
    });
    await db.insert('WeightEntry', {
      'id': 'weight',
      'userDataId': 'missing',
      'timestamp': '2026-01-01',
      'value': 80.0,
    });

    await upgradeFrom15();

    expect(await countRows('WorkoutExercise'), 1);
    expect(await countRows('WorkoutSet', "id = 'set-kept'"), 1);
    expect(await countRows('WorkoutSet'), 1);
    expect(await countRows('WeightEntry'), 0);
  });

  test('removes replaced sessions unless sets were completed', () async {
    final db = await DatabaseHelper().database;
    await insertWorkout(db, 'empty', status: 1, startedAt: '2026-01-01');
    await insertWorkout(
      db,
      'logged',
      status: 1,
      startedAt: '2026-01-02',
      completedSet: true,
    );
    await insertWorkout(db, 'newest', status: 1, startedAt: '2026-01-03');

    final upgraded = await upgradeFrom15();

    final rows = await upgraded.query('Workout', orderBy: 'startedAt');
    expect(rows.map((row) => row['id']), ['logged', 'newest']);
  });

  test('version 3 databases can store template exercises again', () async {
    final db = await DatabaseHelper().database;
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

    final upgraded = await upgradeFrom15();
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
