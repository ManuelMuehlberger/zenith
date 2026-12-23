import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:zenith/services/database_helper.dart';
import 'package:zenith/services/export_import_service.dart';

import '../helpers/test_database.dart';

/// The schema as version 18 created it. Keep it as it is: it stands for the
/// databases on the phones of users.
const _version18Schema = [
  'CREATE TABLE MuscleGroup (name TEXT PRIMARY KEY)',
  '''CREATE TABLE Exercise (
    slug TEXT PRIMARY KEY, name TEXT NOT NULL,
    primaryMuscleGroup TEXT NOT NULL, secondaryMuscleGroups TEXT,
    instructions TEXT, equipment TEXT, image TEXT, animation TEXT,
    muscleActivation TEXT, exerciseIntensity REAL DEFAULT 1.0,
    isBodyWeightExercise INTEGER DEFAULT 0, isCustom INTEGER DEFAULT 0,
    type TEXT NOT NULL DEFAULT 'strength', isArchived INTEGER DEFAULT 0,
    FOREIGN KEY (primaryMuscleGroup) REFERENCES MuscleGroup (name))''',
  '''CREATE TABLE UserData (
    id TEXT PRIMARY KEY, name TEXT NOT NULL, birthdate TEXT NOT NULL,
    gender TEXT NOT NULL DEFAULT 'ratherNotSay',
    units TEXT NOT NULL DEFAULT 'metric', createdAt TEXT NOT NULL,
    theme TEXT NOT NULL DEFAULT 'system')''',
  '''CREATE TABLE WeightEntry (
    id TEXT PRIMARY KEY, userDataId TEXT NOT NULL, timestamp TEXT NOT NULL,
    value REAL NOT NULL,
    FOREIGN KEY (userDataId) REFERENCES UserData (id) ON DELETE CASCADE)''',
  '''CREATE TABLE WorkoutFolder (
    id TEXT PRIMARY KEY, name TEXT NOT NULL, parentFolderId TEXT,
    depth INTEGER NOT NULL DEFAULT 0, orderIndex INTEGER,
    FOREIGN KEY (parentFolderId) REFERENCES WorkoutFolder (id)
    ON DELETE CASCADE)''',
  '''CREATE TABLE WorkoutTemplate (
    id TEXT PRIMARY KEY, name TEXT NOT NULL, description TEXT,
    iconCodePoint INTEGER, colorValue INTEGER, folderId TEXT, notes TEXT,
    lastUsed TEXT, orderIndex INTEGER,
    FOREIGN KEY (folderId) REFERENCES WorkoutFolder (id) ON DELETE SET NULL)''',
  '''CREATE TABLE Workout (
    id TEXT PRIMARY KEY, name TEXT NOT NULL, description TEXT,
    iconCodePoint INTEGER, colorValue INTEGER, folderId TEXT, notes TEXT,
    lastUsed TEXT, orderIndex INTEGER, status INTEGER NOT NULL DEFAULT 0,
    templateId TEXT, startedAt TEXT, completedAt TEXT, mood INTEGER,
    FOREIGN KEY (folderId) REFERENCES WorkoutFolder (id) ON DELETE SET NULL,
    FOREIGN KEY (templateId) REFERENCES Workout (id) ON DELETE SET NULL)''',
  '''CREATE TABLE WorkoutExercise (
    id TEXT PRIMARY KEY, workoutTemplateId TEXT, workoutId TEXT,
    exerciseSlug TEXT NOT NULL, notes TEXT, orderIndex INTEGER,
    FOREIGN KEY (workoutTemplateId) REFERENCES WorkoutTemplate (id)
    ON DELETE CASCADE,
    FOREIGN KEY (workoutId) REFERENCES Workout (id) ON DELETE CASCADE,
    FOREIGN KEY (exerciseSlug) REFERENCES Exercise (slug) ON DELETE CASCADE,
    CHECK ((workoutTemplateId IS NOT NULL AND workoutId IS NULL) OR
      (workoutTemplateId IS NULL AND workoutId IS NOT NULL)))''',
  '''CREATE TABLE WorkoutSet (
    id TEXT PRIMARY KEY, workoutExerciseId TEXT NOT NULL,
    setIndex INTEGER NOT NULL, targetReps INTEGER, targetWeight REAL,
    targetRestSeconds INTEGER, targetDurationSeconds INTEGER,
    targetDifficulty INTEGER, actualReps INTEGER, actualWeight REAL,
    actualDurationSeconds INTEGER, actualDifficulty INTEGER,
    isCompleted INTEGER DEFAULT 0,
    FOREIGN KEY (workoutExerciseId) REFERENCES WorkoutExercise (id)
    ON DELETE CASCADE)''',
  '''CREATE TABLE WorkoutAchievement (
    id TEXT PRIMARY KEY, workoutId TEXT NOT NULL, ruleId TEXT NOT NULL,
    type TEXT NOT NULL, title TEXT NOT NULL, reason TEXT NOT NULL,
    earnedAt TEXT NOT NULL, metricsJson TEXT NOT NULL,
    FOREIGN KEY (workoutId) REFERENCES Workout (id) ON DELETE CASCADE)''',
  'CREATE INDEX idx_WorkoutAchievement_workoutId '
      'ON WorkoutAchievement (workoutId)',
  'CREATE INDEX idx_WorkoutSet_workoutExerciseId '
      'ON WorkoutSet (workoutExerciseId)',
  'CREATE INDEX idx_WorkoutExercise_workoutId ON WorkoutExercise (workoutId)',
  'CREATE INDEX idx_WorkoutExercise_workoutTemplateId '
      'ON WorkoutExercise (workoutTemplateId)',
];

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

/// Writes a version 18 database to [path] and fills it with [fill].
Future<void> _createVersion18(
  String path, [
  Future<void> Function(Database db)? fill,
]) async {
  final db = await openDatabase(path, singleInstance: false);
  for (final statement in _version18Schema) {
    await db.execute(statement);
  }
  await fill?.call(db);
  await db.setVersion(18);
  await db.close();
}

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

  group('folders', () {
    setUp(() async => _createVersion18(await livePath(), _fillFolders));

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
      expect(folders.map((f) => f['parentFolderId']).toSet(), {null});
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
      await db.setVersion(18);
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
      await _createVersion18(await livePath(), (db) async {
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
        't5': 'mosaic white',
        't6': 'horizon orange',
      });
    });

    test('are copied from the template or shared by name', () async {
      await _createVersion18(await livePath(), (db) async {
        await _template(db, 'push', order: 0);
        await _template(db, 'pull', order: 1);
        await _workout(db, 'w1', name: 'Run', day: 1);
        await _workout(db, 'w2', templateId: 'pull', day: 2);
        await _workout(db, 'w3', name: 'Legs', templateId: 'deleted', day: 3);
        await _workout(db, 'w4', name: 'Run', day: 4);
        // Started again from a past workout, which the old home screen does.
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
        await _createVersion18(await livePath(), (db) async {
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
        expect(row['gender'], gender);
        expect(row['birthdate'], '1990-01-01');
      });
    }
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
                    '${column['name']} ${column['type']} '
                        '${column['notnull']} ${column['dflt_value']}',
                ]
              : row['type']!,
      };
    }

    final fresh = await schema(await _upgraded());
    await DatabaseHelper().close();
    File(await livePath()).deleteSync();
    await _createVersion18(await livePath());

    expect(await schema(await _upgraded()), fresh);
  });

  test('an imported version 18 backup is upgraded', () async {
    await _upgraded();
    final backup = '${await livePath()}.picked';
    await _createVersion18(backup, _fillFolders);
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
    expect(await countRows('WorkoutFolder', 'parentFolderId IS NOT NULL'), 0);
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
