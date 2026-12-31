import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:zenith/models/muscle_group.dart';
import 'package:zenith/services/database_helper.dart';
import 'package:zenith/services/redesign_migration.dart';

import '../helpers/version18.dart';

const _assetKey = 'assets/gym_exercises_complete.toml';
const _databaseName = 'workout_tracker.db';
const _pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');

const _seedToml = '''
[exercise_001_bench_press]
name = "Bench Press"
slug = "bench-press"
primary_muscle_group = "Chest"
secondary_muscle_groups = ["Triceps"]
muscle_activation = { "Chest" = 1.0, "Triceps" = 0.45, "Core" = 0.1 }
exercise_intensity = 0.9
instructions = ["Lie on bench", "Press bar"]
equipment = "Barbell"
bodyweight = false
image = "bench.png"
animation = "bench.gif"

[exercise_002_push_up]
name = "Push Up"
slug = "push-up"
primary_muscle_group = "Chest"
secondary_muscle_groups = ["Triceps", "Shoulders"]
instructions = ["Get into plank", "Push"]
equipment = "None"
bodyweight = true
image = ""
animation = ""

[exercise_003_plank]
name = "Plank"
slug = "plank"
primary_muscle_group = "Core"
secondary_muscle_groups = ["Abs"]
instructions = ["Brace core"]
equipment = "None"
bodyweight = true
image = ""
animation = ""

[exercise_004_missing_primary]
name = "Missing Primary"
slug = "missing-primary"
primary_muscle_group = ""
secondary_muscle_groups = []
instructions = ["Skip me"]
equipment = "None"
bodyweight = false
image = ""
animation = ""

[exercise_005_invalid_primary]
name = "Invalid Primary"
slug = "invalid-primary"
primary_muscle_group = "Mystery"
secondary_muscle_groups = []
instructions = ["Skip me too"]
equipment = "Cable"
bodyweight = false
image = ""
animation = ""
''';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late DatabaseHelper databaseHelper;
  late String databasePath;
  late Directory testDirectory;
  late DatabaseFactory? originalDatabaseFactory;
  var helperOpened = false;

  Future<void> stubAsset(String content) async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMessageHandler('flutter/assets', (
      ByteData? message,
    ) async {
      if (message == null) {
        return null;
      }

      final key = utf8.decode(
        message.buffer.asUint8List(
          message.offsetInBytes,
          message.lengthInBytes,
        ),
      );
      if (key != _assetKey) {
        return null;
      }

      final bytes = Uint8List.fromList(utf8.encode(content));
      return ByteData.sublistView(bytes);
    });
  }

  Future<List<String>> tableNames(Database db) async {
    final rows = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' ORDER BY name",
    );
    return rows
        .map((row) => row['name'] as String)
        .where((name) => !name.startsWith('sqlite_'))
        .toList();
  }

  Future<List<String>> columnNames(Database db, String tableName) async {
    final rows = await db.rawQuery('PRAGMA table_info($tableName)');
    return rows.map((row) => row['name'] as String).toList();
  }

  Future<Database> openHelperDatabase() async {
    final db = await databaseHelper.database;
    helperOpened = true;
    return db;
  }

  Future<void> createVersion1Database(String path) async {
    final db = await databaseFactory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE WorkoutFolder (
              id TEXT PRIMARY KEY,
              name TEXT NOT NULL,
              orderIndex INTEGER
            )
          ''');
          await db.execute('''
            CREATE TABLE Workout (
              id TEXT PRIMARY KEY,
              name TEXT NOT NULL,
              iconCodePoint INTEGER,
              colorValue INTEGER,
              folderId TEXT,
              notes TEXT,
              lastUsed TEXT,
              orderIndex INTEGER
            )
          ''');
          await db.execute('''
            CREATE TABLE WorkoutExercise (
              id TEXT PRIMARY KEY,
              workoutId TEXT NOT NULL,
              exerciseSlug TEXT NOT NULL,
              notes TEXT,
              orderIndex INTEGER
            )
          ''');
          await db.execute('''
            CREATE TABLE WorkoutSet (
              id TEXT PRIMARY KEY,
              workoutExerciseId TEXT NOT NULL,
              setIndex INTEGER NOT NULL,
              targetReps INTEGER,
              targetWeight REAL,
              targetRestSeconds INTEGER
            )
          ''');

          await db.insert('Workout', {'id': 'workout-1', 'name': 'Legacy'});
          await db.insert('WorkoutExercise', {
            'id': 'exercise-1',
            'workoutId': 'workout-1',
            'exerciseSlug': 'legacy-exercise',
          });
          await db.insert('WorkoutSet', {
            'id': 'set-1',
            'workoutExerciseId': 'exercise-1',
            'setIndex': 0,
            'targetReps': 10,
            'targetWeight': 60.0,
          });
        },
      ),
    );
    await db.close();
  }

  Future<void> createVersion2PartiallyMigratedDatabase(String path) async {
    final db = await databaseFactory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 2,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE MuscleGroup (
              name TEXT PRIMARY KEY
            )
          ''');
          await db.insert('MuscleGroup', {'name': 'Chest'});

          await db.execute('''
            CREATE TABLE Exercise (
              slug TEXT PRIMARY KEY,
              name TEXT NOT NULL,
              primaryMuscleGroup TEXT NOT NULL,
              secondaryMuscleGroups TEXT,
              instructions TEXT,
              equipment TEXT,
              image TEXT,
              animation TEXT,
              isBodyWeightExercise INTEGER DEFAULT 0
            )
          ''');
          await db.insert('Exercise', {
            'slug': 'legacy-exercise',
            'name': 'Legacy Exercise',
            'primaryMuscleGroup': 'Chest',
            'secondaryMuscleGroups': '[]',
            'instructions': '[]',
            'equipment': 'Legacy',
            'image': '',
            'animation': '',
            'isBodyWeightExercise': 0,
          });

          await db.execute('''
            CREATE TABLE UserData (
              id TEXT PRIMARY KEY,
              name TEXT NOT NULL,
              birthdate TEXT NOT NULL,
              gender TEXT NOT NULL DEFAULT 'ratherNotSay',
              units TEXT NOT NULL DEFAULT 'metric',
              createdAt TEXT NOT NULL,
              theme TEXT NOT NULL DEFAULT 'dark'
            )
          ''');
          await db.execute('''
            CREATE TABLE WeightEntry (
              id TEXT PRIMARY KEY,
              userDataId TEXT NOT NULL,
              timestamp TEXT NOT NULL,
              value REAL NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE WorkoutFolder (
              id TEXT PRIMARY KEY,
              name TEXT NOT NULL,
              orderIndex INTEGER
            )
          ''');
          await db.execute('''
            CREATE TABLE Workout (
              id TEXT PRIMARY KEY,
              name TEXT NOT NULL,
              description TEXT,
              iconCodePoint INTEGER,
              colorValue INTEGER,
              folderId TEXT,
              notes TEXT,
              lastUsed TEXT,
              orderIndex INTEGER,
              status INTEGER DEFAULT 0,
              templateId TEXT,
              startedAt TEXT,
              completedAt TEXT,
              mood INTEGER
            )
          ''');
          await db.execute('''
            CREATE TABLE WorkoutExercise (
              id TEXT PRIMARY KEY,
              workoutTemplateId TEXT,
              workoutId TEXT,
              exerciseSlug TEXT NOT NULL,
              notes TEXT,
              orderIndex INTEGER
            )
          ''');
          await db.execute('''
            CREATE TABLE WorkoutSet (
              id TEXT PRIMARY KEY,
              workoutExerciseId TEXT NOT NULL,
              setIndex INTEGER NOT NULL,
              targetReps INTEGER,
              targetWeight REAL,
              targetRestSeconds INTEGER,
              actualReps INTEGER,
              actualWeight REAL,
              isCompleted INTEGER DEFAULT 0
            )
          ''');
        },
      ),
    );
    await db.close();
  }

  setUpAll(() async {
    sqfliteFfiInit();
    originalDatabaseFactory = databaseFactoryOrNull;
    databaseFactory = databaseFactoryFfi;

    testDirectory = Directory(
      '${Directory.current.path}${Platform.pathSeparator}.dart_tool'
      '${Platform.pathSeparator}database_helper_test',
    );
    if (!await testDirectory.exists()) {
      await testDirectory.create(recursive: true);
    }
  });

  tearDownAll(() async {
    databaseFactoryOrNull = originalDatabaseFactory;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMessageHandler('flutter/assets', null);
    messenger.setMockMethodCallHandler(_pathProviderChannel, null);
    if (await testDirectory.exists()) {
      await testDirectory.delete(recursive: true);
    }
  });

  setUp(() async {
    helperOpened = false;
    databaseHelper = DatabaseHelper();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_pathProviderChannel, (methodCall) async {
          if (methodCall.method == 'getApplicationDocumentsDirectory') {
            return testDirectory.path;
          }
          return null;
        });
    databasePath =
        '${testDirectory.path}${Platform.pathSeparator}$_databaseName';
    await databaseFactory.deleteDatabase(databasePath);
    await stubAsset(_seedToml);
  });

  tearDown(() async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMessageHandler('flutter/assets', null);
    messenger.setMockMethodCallHandler(_pathProviderChannel, null);
    if (helperOpened) {
      await databaseHelper.close();
    }
    await databaseFactory.deleteDatabase(databasePath);
  });

  Future<void> expectNoOldColumns(Database db) async {
    for (final (table, old) in [
      ('UserData', ['birthdate', 'gender', 'theme']),
      ('WorkoutFolder', ['parentFolderId']),
      ('WorkoutTemplate', ['iconCodePoint', 'colorValue']),
      ('Workout', ['iconCodePoint', 'colorValue']),
    ]) {
      final columns = await columnNames(db, table);
      expect(columns.toSet().intersection(old.toSet()), isEmpty);
    }
    final foreignKeys = await db.rawQuery('PRAGMA foreign_keys');
    expect(foreignKeys.single.values.single, 0);
  }

  group('DatabaseHelper', () {
    test('a new database reports the schema version', () async {
      final db = await openHelperDatabase();

      expect(await db.getVersion(), DatabaseHelper.schemaVersion);
    });

    test('a database apart from the app has the same schema', () async {
      final own = await openHelperDatabase();
      final folder = Directory.systemTemp.createTempSync('zenith_apart');
      final other = await DatabaseHelper.createAt('${folder.path}/a.db');
      Future<Object?> schema(Database db) =>
          db.query('sqlite_master', columns: ['name', 'sql'], orderBy: 'name');
      expect(await schema(other), await schema(own));
      expect(await other.getVersion(), DatabaseHelper.schemaVersion);
      expect(other.path, isNot(own.path));
      await other.close();
      folder.deleteSync(recursive: true);
      expect(own.isOpen, isTrue);
    });

    Future<void> expectChildLookupsIndexed(Database db) async {
      for (final (table, column) in [
        ('WorkoutSet', 'workoutExerciseId'),
        ('WorkoutExercise', 'workoutId'),
        ('WorkoutExercise', 'workoutTemplateId'),
      ]) {
        final plan = await db.rawQuery(
          "EXPLAIN QUERY PLAN SELECT * FROM $table WHERE $column = 'a'",
        );
        expect(plan.toString(), contains('idx_${table}_$column'));
      }
    }

    test('a fresh install indexes the child lookups', () async {
      await expectChildLookupsIndexed(await openHelperDatabase());
    });

    /// Writes a version 18 database and lets [change] make it [version].
    Future<void> createOldDatabase(
      int version,
      Future<void> Function(Database db) change,
    ) async {
      await createVersion18(databasePath);
      final db = await openDatabase(databasePath, singleInstance: false);
      await change(db);
      await db.setVersion(version);
      await db.close();
    }

    test('upgrading from version 14 adds the lookup indexes', () async {
      await createOldDatabase(14, (db) async {
        final indexes = await db.rawQuery(
          "SELECT name FROM sqlite_master WHERE type = 'index' "
          "AND name LIKE 'idx_Workout%'",
        );
        for (final index in indexes) {
          await db.execute('DROP INDEX ${index['name']}');
        }
      });

      final upgraded = await openHelperDatabase();

      expect(await upgraded.getVersion(), DatabaseHelper.schemaVersion);
      await expectChildLookupsIndexed(upgraded);
    });

    test('a fresh install has the columns of the redesign', () async {
      final db = await openHelperDatabase();

      expect(
        await columnNames(db, 'UserData'),
        containsAll(['figure', 'weeklyGoal', 'restSeconds', 'vibrate']),
      );
      for (final table in ['WorkoutTemplate', 'Workout']) {
        expect(
          await columnNames(db, table),
          containsAll(['coverStyle', 'coverColor']),
        );
      }
      expect(await columnNames(db, 'Exercise'), contains('logsLevel'));
    });

    test('upgrading from version 19 adds the level of exercises', () async {
      await createOldDatabase(19, (db) async {
        await RedesignMigration.addColumns(db);
        await db.execute('ALTER TABLE Exercise DROP COLUMN logsLevel');
        await db.insert('Exercise', {
          'slug': 'own',
          'name': 'Own',
          'primaryMuscleGroup': 'Chest',
          'isCustom': 1,
        });
      });

      final upgraded = await openHelperDatabase();

      final levels = await upgraded.rawQuery(
        'SELECT DISTINCT logsLevel FROM Exercise',
      );
      expect(levels.single['logsLevel'], 1);
    });

    test('a fresh install has none of the columns of the old app', () async {
      final db = await openHelperDatabase();

      await expectNoOldColumns(db);
      expect(await db.rawQuery('PRAGMA foreign_key_check'), isEmpty);
    });

    test('databasePath uses the application documents directory', () async {
      expect(await databaseHelper.databasePath, databasePath);
    });

    test(
      'bootstraps schema, seeds exercises, and reuses the database instance',
      () async {
        final db = await openHelperDatabase();
        final cachedDb = await databaseHelper.database;

        expect(identical(db, cachedDb), isTrue);

        expect(
          await tableNames(db),
          containsAll(<String>[
            'Exercise',
            'MuscleGroup',
            'UserData',
            'WeightEntry',
            'Workout',
            'WorkoutAchievement',
            'WorkoutExercise',
            'WorkoutFolder',
            'WorkoutSet',
            'WorkoutTemplate',
          ]),
        );
        await expectNoOldColumns(db);
        expect(await columnNames(db, 'Exercise'), contains('isCustom'));
        expect(await columnNames(db, 'Exercise'), contains('muscleActivation'));
        expect(
          await columnNames(db, 'Exercise'),
          contains('exerciseIntensity'),
        );
        expect(
          await columnNames(db, 'WorkoutAchievement'),
          containsAll([
            'id',
            'workoutId',
            'ruleId',
            'type',
            'title',
            'reason',
            'earnedAt',
            'metricsJson',
          ]),
        );

        final seededExercises = await db.query('Exercise', orderBy: 'slug ASC');
        expect(seededExercises.map((row) => row['slug']), [
          'bench-press',
          'plank',
          'push-up',
        ]);

        final plank = seededExercises.firstWhere(
          (row) => row['slug'] == 'plank',
        );
        expect(plank['isBodyWeightExercise'], 1);
        expect(plank['isCustom'], 0);
        expect(
          jsonDecode(plank['instructions'] as String),
          equals(['Brace core']),
        );
        final benchPress = seededExercises.firstWhere(
          (row) => row['slug'] == 'bench-press',
        );
        expect(jsonDecode(benchPress['muscleActivation'] as String), {
          'Chest': 1.0,
          'Triceps': 0.45,
          'Core': 0.1,
        });
        expect(benchPress['exerciseIntensity'], 0.9);

        final muscleGroups = await db.query('MuscleGroup');
        expect(muscleGroups, hasLength(MuscleGroup.values.length));
      },
    );

    test('close does not open a database that was never used', () async {
      await DatabaseHelper().close();

      expect(File(databasePath).existsSync(), isFalse);
    });

    test('simultaneous first reads share one database', () async {
      final helper = DatabaseHelper();

      final [first, second] = await Future.wait([
        helper.database,
        helper.database,
      ]);

      expect(second, same(first));
    });

    test(
      'close resets the singleton connection so the database can reopen',
      () async {
        final firstOpen = await openHelperDatabase();

        await databaseHelper.close();
        helperOpened = false;

        final secondOpen = await openHelperDatabase();

        expect(identical(firstOpen, secondOpen), isFalse);
        expect(await secondOpen.query('Exercise'), hasLength(3));
      },
    );

    test('upgrades a version 1 database to the latest schema', () async {
      await createVersion1Database(databasePath);

      final db = await openHelperDatabase();

      expect(
        await columnNames(db, 'Workout'),
        containsAll([
          'description',
          'status',
          'templateId',
          'startedAt',
          'completedAt',
          'mood',
        ]),
      );
      expect(
        await columnNames(db, 'WorkoutSet'),
        containsAll(['actualReps', 'actualWeight', 'isCompleted']),
      );
      expect(
        await tableNames(db),
        containsAll(<String>[
          'Exercise',
          'MuscleGroup',
          'UserData',
          'WeightEntry',
          'WorkoutAchievement',
          'WorkoutTemplate',
        ]),
      );
      await expectNoOldColumns(db);
      expect(await columnNames(db, 'Exercise'), contains('isArchived'));
      expect(await columnNames(db, 'Exercise'), contains('isCustom'));
      expect(await columnNames(db, 'Exercise'), contains('muscleActivation'));
      expect(await columnNames(db, 'Exercise'), contains('exerciseIntensity'));
      expect(await tableNames(db), contains('WorkoutAchievement'));

      final workoutSet = await db.query(
        'WorkoutSet',
        where: 'id = ?',
        whereArgs: ['set-1'],
      );
      expect(workoutSet.single['isCompleted'], 0);
      // There is no profile set to pounds, so nothing is converted.
      expect(workoutSet.single['targetWeight'], 60);
      expect(await db.query('Exercise'), hasLength(3));
    });

    test('upgrades tolerate partially applied legacy migrations', () async {
      await createVersion2PartiallyMigratedDatabase(databasePath);

      final db = await openHelperDatabase();

      expect(await columnNames(db, 'Workout'), contains('description'));
      expect(await columnNames(db, 'Workout'), contains('mood'));
      await expectNoOldColumns(db);
      expect(await columnNames(db, 'Exercise'), contains('isCustom'));
      expect(await columnNames(db, 'Exercise'), contains('muscleActivation'));
      expect(await columnNames(db, 'Exercise'), contains('exerciseIntensity'));
      expect(await tableNames(db), contains('WorkoutAchievement'));
      expect(
        await columnNames(db, 'WorkoutExercise'),
        contains('workoutTemplateId'),
      );
      expect(await tableNames(db), contains('WorkoutTemplate'));

      final exercises = await db.query('Exercise', orderBy: 'slug ASC');
      expect(exercises.map((row) => row['slug']), [
        'bench-press',
        'plank',
        'push-up',
      ]);
      expect(exercises.any((row) => row['slug'] == 'legacy-exercise'), isFalse);
    });

    test(
      'rethrows bootstrap failures and can recover on a later attempt',
      () async {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(_pathProviderChannel, (methodCall) async {
              throw PlatformException(
                code: 'path-error',
                message: 'documents directory unavailable',
              );
            });

        await expectLater(databaseHelper.database, throwsException);

        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(_pathProviderChannel, (methodCall) async {
              if (methodCall.method == 'getApplicationDocumentsDirectory') {
                return testDirectory.path;
              }
              return null;
            });
        final db = await openHelperDatabase();

        expect(await db.query('Exercise'), hasLength(3));
      },
    );
  });

  test('upgrading from version 23 adds the table of switches', () async {
    final created = await openHelperDatabase();
    await created.execute('DROP TABLE ExerciseSwitch');
    await created.insert('Workout', {'id': 'kept', 'name': 'Kept'});
    await created.setVersion(23);
    await databaseHelper.close();

    final upgraded = await openHelperDatabase();

    expect(await upgraded.getVersion(), DatabaseHelper.schemaVersion);
    expect(await columnNames(upgraded, 'ExerciseSwitch'), [
      'id',
      'workoutId',
      'fromSlug',
      'toSlug',
      'switchedAt',
    ]);
    expect(await upgraded.query('Workout'), hasLength(1));
  });

  test('upgrading from version 24 keeps every set as a normal one', () async {
    final created = await openHelperDatabase();
    await created.execute('ALTER TABLE WorkoutSet DROP COLUMN kind');
    await created.insert('Workout', {'id': 'kept', 'name': 'Kept'});
    await created.insert('WorkoutExercise', {
      'id': 'entry',
      'workoutId': 'kept',
      'exerciseSlug': 'bench-press',
    });
    await created.insert('WorkoutSet', {
      'id': 'set',
      'workoutExerciseId': 'entry',
      'setIndex': 0,
      'actualReps': 8,
    });
    await created.setVersion(24);
    await databaseHelper.close();

    final upgraded = await openHelperDatabase();

    expect(await upgraded.getVersion(), DatabaseHelper.schemaVersion);
    final set = (await upgraded.query('WorkoutSet')).single;
    expect((set['kind'], set['actualReps']), ('normal', 8));
  });

  test('upgrading from version 25 keeps plans at "Last time"', () async {
    final created = await openHelperDatabase();
    for (final (table, column) in [
      ('WorkoutExercise', 'weightWay'),
      ('WorkoutExercise', 'topReps'),
      ('WorkoutSet', 'startReps'),
      ('WorkoutSet', 'startWeight'),
    ]) {
      await created.execute('ALTER TABLE $table DROP COLUMN $column');
    }
    await created.insert('Workout', {'id': 'kept', 'name': 'Kept'});
    await created.insert('WorkoutExercise', {
      'id': 'entry',
      'workoutId': 'kept',
      'exerciseSlug': 'bench-press',
    });
    await created.insert('WorkoutSet', {
      'id': 'set',
      'workoutExerciseId': 'entry',
      'setIndex': 0,
      'targetWeight': 80.0,
    });
    await created.setVersion(25);
    await databaseHelper.close();

    final upgraded = await openHelperDatabase();

    expect(await upgraded.getVersion(), DatabaseHelper.schemaVersion);
    final exercise = (await upgraded.query('WorkoutExercise')).single;
    expect((exercise['weightWay'], exercise['topReps']), ('last', null));
    final set = (await upgraded.query('WorkoutSet')).single;
    expect((set['startReps'], set['startWeight']), (null, null));
    expect(set['targetWeight'], 80.0);
  });

  test('upgrading from version 26 keeps the sets, none changed', () async {
    final created = await openHelperDatabase();
    for (final column in ['changedReps', 'changedWeight']) {
      await created.execute('ALTER TABLE WorkoutSet DROP COLUMN $column');
    }
    await created.insert('Workout', {'id': 'kept', 'name': 'Kept'});
    await created.insert('WorkoutExercise', {
      'id': 'entry',
      'workoutId': 'kept',
      'exerciseSlug': 'bench-press',
    });
    await created.insert('WorkoutSet', {
      'id': 'set',
      'workoutExerciseId': 'entry',
      'setIndex': 0,
      'targetWeight': 80.0,
      'startWeight': 82.5,
    });
    await created.setVersion(26);
    await databaseHelper.close();

    final upgraded = await openHelperDatabase();

    expect(await upgraded.getVersion(), DatabaseHelper.schemaVersion);
    final set = (await upgraded.query('WorkoutSet')).single;
    expect((set['changedReps'], set['changedWeight']), (null, null));
    expect((set['targetWeight'], set['startWeight']), (80.0, 82.5));
  });

  test('upgrading from version 27 refreshes the bundled exercises', () async {
    final created = await openHelperDatabase();
    await created.update('Exercise', {
      'secondaryMuscleGroups': '[]',
    }, where: "slug = 'bench-press'");
    await created.setVersion(27);
    await databaseHelper.close();

    final upgraded = await openHelperDatabase();

    final row = (await upgraded.query(
      'Exercise',
      where: "slug = 'bench-press'",
    )).single;
    expect(row['secondaryMuscleGroups'], '["Triceps"]');
  });

  test('the copy of a backup is upgraded beside the open data', () async {
    final live = await openHelperDatabase();
    final copy = '$databasePath.import';
    await createVersion18(copy, (db) async {
      await db.insert('WorkoutTemplate', {'id': 'p', 'name': 'Push'});
    });

    await databaseHelper.upgradeCopy(copy);

    final db = await openDatabase(copy, singleInstance: false);
    expect(await db.getVersion(), DatabaseHelper.schemaVersion);
    expect(
      await columnNames(db, 'WorkoutSet'),
      unorderedEquals(await columnNames(live, 'WorkoutSet')),
    );
    expect((await db.query('WorkoutTemplate')).single['name'], 'Push');
    await db.close();
    expect(await live.query('WorkoutTemplate'), isEmpty);
  });

  test('a fresh install has the tables of the gym', () async {
    final db = await openHelperDatabase();

    expect(await columnNames(db, 'Gym'), [
      'id',
      'name',
      'orderIndex',
      'platesOffKg',
      'platesOffLb',
      'dumbbellsKg',
      'dumbbellsLb',
      'highestLevel',
    ]);
    expect((await db.query('Gym')).single['highestLevel'], 20);
    expect(await columnNames(db, 'GymMachine'), [
      'gymId',
      'exerciseSlug',
      'loadsPlates',
    ]);
    expect((await db.query('Gym')).single['platesOffKg'], '15');
  });

  test('a fresh install has the columns of versions 22 and 23', () async {
    final db = await openHelperDatabase();

    expect(
      await columnNames(db, 'UserData'),
      containsAll([
        'restTimer',
        'plateColours',
        'platesOffKg',
        'platesOffLb',
        'dumbbellsKg',
        'restSound',
        'dumbbellsLb',
      ]),
    );
    expect(await columnNames(db, 'Exercise'), contains('loadsPlates'));
    expect(await columnNames(db, 'PlanDraft'), [
      'planId',
      'content',
      'changedAt',
    ]);
  });
}
