import 'dart:io';

import 'package:sqflite/sqflite.dart';

import 'bundled_exercises.dart';

/// Schema of the WorkoutExercise table. A row belongs to either a template or
/// a workout.
const String workoutExerciseTableSql = '''
  CREATE TABLE WorkoutExercise (
    id TEXT PRIMARY KEY,
    workoutTemplateId TEXT,
    workoutId TEXT,
    exerciseSlug TEXT NOT NULL,
    notes TEXT,
    orderIndex INTEGER,
    weightWay TEXT NOT NULL DEFAULT 'last', -- last, climbs, fixed
    topReps INTEGER,
    FOREIGN KEY (workoutTemplateId) REFERENCES WorkoutTemplate (id) ON DELETE CASCADE,
    FOREIGN KEY (workoutId) REFERENCES Workout (id) ON DELETE CASCADE,
    FOREIGN KEY (exerciseSlug) REFERENCES Exercise (slug) ON DELETE CASCADE,
    CHECK ((workoutTemplateId IS NOT NULL AND workoutId IS NULL) OR (workoutTemplateId IS NULL AND workoutId IS NOT NULL))
  )
''';

// policy: allow-public-api split out of DatabaseHelper, its only caller.
/// The version 16 upgrade: repairs data that earlier versions left behind.
class DatabaseRepair {
  const DatabaseRepair._();

  /// SQLITE_CORRUPT and SQLITE_NOTADB, what Android takes for corruption.
  static const _damageCodes = {11, 26};

  /// Throws if the file is damaged, before it is opened for writing: Android
  /// then deletes it and starts an empty one. A read-only open does not, see
  /// `Database.openReadOnly` of sqflite_android. It reads the header and the
  /// list of tables only, so it costs next to nothing.
  static Future<void> refuseDamaged(String path) async {
    if (!await File(path).exists()) return;
    Database? database;
    try {
      database = await openDatabase(
        path,
        readOnly: true,
        singleInstance: false,
      );
      await database.rawQuery('SELECT count(*) FROM sqlite_master');
    } on DatabaseException catch (error) {
      // The code is extended, its low byte is the kind of error. Everything
      // else is for the real open, such as a write that was not finished.
      if (_damageCodes.contains((error.getResultCode() ?? 0) & 0xff)) rethrow;
    } finally {
      await database?.close();
    }
  }

  static Future<void> run(DatabaseExecutor db) async {
    await _allowTemplateExercises(db);
    await _deleteReplacedSessions(db);
    await _deleteOrphans(db);
    await BundledExercises.sync(db);
  }

  /// Databases created before version 4 still require a workout for every
  /// exercise, so they cannot store the exercises of a template.
  static Future<void> _allowTemplateExercises(DatabaseExecutor db) async {
    final columns = await db.rawQuery('PRAGMA table_info(WorkoutExercise)');
    final workoutId = columns.firstWhere((c) => c['name'] == 'workoutId');
    if (workoutId['notnull'] == 0) {
      return;
    }
    // Copying out and back keeps WorkoutSet pointing at the right table, which
    // a rename would change.
    await db.execute(
      'CREATE TABLE WorkoutExerciseV3 AS SELECT * FROM WorkoutExercise',
    );
    await db.execute('DROP TABLE WorkoutExercise');
    await db.execute(workoutExerciseTableSql);
    await db.execute('''
      INSERT INTO WorkoutExercise (id, workoutId, exerciseSlug, notes, orderIndex)
      SELECT id, workoutId, exerciseSlug, notes, orderIndex
      FROM WorkoutExerciseV3
    ''');
    await db.execute('DROP TABLE WorkoutExerciseV3');
    for (final column in ['workoutId', 'workoutTemplateId']) {
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_WorkoutExercise_$column '
        'ON WorkoutExercise ($column)',
      );
    }
  }

  /// Starting a workout used to leave the previous one in progress, and it
  /// came back after a restart. Sessions with completed sets are kept.
  static Future<void> _deleteReplacedSessions(DatabaseExecutor db) async {
    await db.rawDelete('''
      DELETE FROM Workout
      WHERE status = 1
        AND id <> (
          SELECT id FROM Workout
          WHERE status = 1 ORDER BY startedAt DESC LIMIT 1
        )
        AND NOT EXISTS (
          SELECT 1 FROM WorkoutExercise e
          JOIN WorkoutSet s ON s.workoutExerciseId = e.id
          WHERE e.workoutId = Workout.id AND s.isCompleted = 1
        )
    ''');
  }

  /// Foreign keys are declared but not enforced, so nothing cascaded.
  static Future<void> _deleteOrphans(DatabaseExecutor db) async {
    await db.rawDelete('''
      DELETE FROM WorkoutExercise
      WHERE (workoutId IS NOT NULL
          AND workoutId NOT IN (SELECT id FROM Workout))
        OR (workoutTemplateId IS NOT NULL
          AND workoutTemplateId NOT IN (SELECT id FROM WorkoutTemplate))
    ''');
    for (final (table, column, parent) in [
      ('WorkoutSet', 'workoutExerciseId', 'WorkoutExercise'),
      ('WorkoutAchievement', 'workoutId', 'Workout'),
    ]) {
      await db.rawDelete(
        'DELETE FROM $table WHERE $column NOT IN (SELECT id FROM $parent)',
      );
    }
    // Without any profile the body weights wait for the one set up next.
    await db.rawDelete(
      'DELETE FROM WeightEntry WHERE userDataId NOT IN (SELECT id FROM UserData) '
      'AND EXISTS (SELECT 1 FROM UserData)',
    );
  }
}
