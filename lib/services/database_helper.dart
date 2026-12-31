import 'dart:async';
import 'dart:io';

import 'package:logging/logging.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import 'package:zenith/models/muscle_group.dart';
import 'package:zenith/services/bundled_exercises.dart';
import 'package:zenith/services/database_repair.dart';
import 'package:zenith/services/exercise_switch_service.dart';
import 'package:zenith/services/gym_migration.dart';
import 'package:zenith/services/redesign_migration.dart';

import 'weight_unit_migration.dart';

class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  factory DatabaseHelper() => _instance;
  DatabaseHelper._internal();

  static Future<Database>? _database;
  static final Logger _logger = Logger('DatabaseHelper');

  static const String _dbName = 'workout_tracker.db';

  /// Schema version this build creates and can upgrade to.
  static const int schemaVersion = 31; // The highest cardio level of a gym

  Future<String> get databasePath async {
    final documentsDirectory = await getApplicationDocumentsDirectory();
    return _joinPath(documentsDirectory.path, _dbName);
  }

  /// Callers that ask while the database is still opening share one attempt.
  Future<Database> get database => _database ??= _openOnce();

  Future<Database> _openOnce() async {
    try {
      final database = await _initDB();
      _logger.info('Database initialization completed successfully');
      return database;
    } catch (e) {
      _logger.severe('Failed to initialize database: $e');
      _database = null;
      rethrow;
    }
  }

  Future<Database> _initDB() async {
    try {
      _logger.info('Getting application documents directory');
      final Directory documentsDirectory =
          await getApplicationDocumentsDirectory();
      final String path = _joinPath(documentsDirectory.path, _dbName);
      _logger.info('Database path: $path');

      await DatabaseRepair.refuseDamaged(path);

      _logger.info('Opening database with version $schemaVersion');
      return await openDatabase(
        path,
        version: schemaVersion,
        // Upgrades build tables again, which must not touch other tables. It
        // cannot be changed inside the transaction of an upgrade.
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = OFF'),
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      );
    } catch (e) {
      _logger.severe('Error during database initialization: $e');
      rethrow;
    }
  }

  /// Brings the copy of a backup at [path] to the schema of this version, with
  /// the same steps as the data of the app.
  // policy: allow-public-api used before a backup is compared with the phone.
  Future<void> upgradeCopy(String path) async {
    final database = await openDatabase(
      path,
      version: schemaVersion,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = OFF'),
      onUpgrade: _onUpgrade,
      singleInstance: false,
    );
    await database.close();
  }

  /// Makes a new database of this version at [path], which has nothing to do
  /// with the data of the app.
  // policy: allow-public-api the sync is measured with made up training.
  static Future<Database> createAt(String path) => openDatabase(
    path,
    version: schemaVersion,
    onConfigure: (db) => db.execute('PRAGMA foreign_keys = OFF'),
    onCreate: DatabaseHelper()._onCreate,
    singleInstance: false,
  );

  String _joinPath(String directoryPath, String fileName) {
    if (directoryPath.endsWith(Platform.pathSeparator)) {
      return '$directoryPath$fileName';
    }
    return '$directoryPath${Platform.pathSeparator}$fileName';
  }

  Future<void> _onCreate(Database db, int version) async {
    _logger.info('Creating new database with version $version');

    try {
      // Create MuscleGroup table
      _logger.info('Creating MuscleGroup table');
      await db.execute('''
        CREATE TABLE MuscleGroup (
          name TEXT PRIMARY KEY
        )
      ''');

      // Create Exercise table
      _logger.info('Creating Exercise table');
      await db.execute('''
        CREATE TABLE Exercise (
          slug TEXT PRIMARY KEY,
          name TEXT NOT NULL,
          primaryMuscleGroup TEXT NOT NULL,
          secondaryMuscleGroups TEXT, -- JSON encoded list
          instructions TEXT, -- JSON encoded list
          equipment TEXT,
          image TEXT,
          animation TEXT,
          muscleActivation TEXT, -- JSON encoded muscle intensity map
          exerciseIntensity REAL DEFAULT 1.0,
          isBodyWeightExercise INTEGER DEFAULT 0, -- 0 for false, 1 for true
          isCustom INTEGER DEFAULT 0, -- 0 for bundled, 1 for user-created
          type TEXT NOT NULL DEFAULT 'strength',
          isArchived INTEGER DEFAULT 0, -- 1 once the user deleted it
          FOREIGN KEY (primaryMuscleGroup) REFERENCES MuscleGroup (name)
        )
      ''');

      // Create UserData table
      _logger.info('Creating UserData table');
      await db.execute('''
        CREATE TABLE UserData (
          id TEXT PRIMARY KEY,
          name TEXT NOT NULL,
          units TEXT NOT NULL DEFAULT 'metric',
          createdAt TEXT NOT NULL -- ISO8601 string
        )
      ''');

      // Create WeightEntry table
      _logger.info('Creating WeightEntry table');
      await db.execute('''
        CREATE TABLE WeightEntry (
          id TEXT PRIMARY KEY,
          userDataId TEXT NOT NULL,
          timestamp TEXT NOT NULL, -- ISO8601 string
          value REAL NOT NULL,
          FOREIGN KEY (userDataId) REFERENCES UserData (id) ON DELETE CASCADE
        )
      ''');

      // Create WorkoutFolder table
      _logger.info('Creating WorkoutFolder table');
      await db.execute('''
        CREATE TABLE WorkoutFolder (
          id TEXT PRIMARY KEY,
          name TEXT NOT NULL,
          depth INTEGER NOT NULL DEFAULT 0,
          orderIndex INTEGER
        )
      ''');

      // Create WorkoutTemplate table
      _logger.info('Creating WorkoutTemplate table');
      await db.execute('''
        CREATE TABLE WorkoutTemplate (
          id TEXT PRIMARY KEY,
          name TEXT NOT NULL,
          description TEXT,
          folderId TEXT,
          notes TEXT,
          lastUsed TEXT, -- ISO8601 string
          orderIndex INTEGER,
          FOREIGN KEY (folderId) REFERENCES WorkoutFolder (id) ON DELETE SET NULL
        )
      ''');

      // Create Workout table
      _logger.info('Creating Workout table');
      await db.execute('''
        CREATE TABLE Workout (
          id TEXT PRIMARY KEY,
          name TEXT NOT NULL,
          description TEXT,
          folderId TEXT,
          notes TEXT,
          lastUsed TEXT, -- ISO8601 string
          orderIndex INTEGER,
          status INTEGER NOT NULL DEFAULT 0, -- 0: template, 1: inProgress, 2: completed
          templateId TEXT, -- Links a session to its template
          startedAt TEXT, -- ISO8601 string
          completedAt TEXT, -- ISO8601 string
          mood INTEGER,
          FOREIGN KEY (folderId) REFERENCES WorkoutFolder (id) ON DELETE SET NULL
        )
      ''');

      // Create WorkoutExercise table
      _logger.info('Creating WorkoutExercise table');
      await db.execute(workoutExerciseTableSql);

      // Create WorkoutSet table
      _logger.info('Creating WorkoutSet table');
      await db.execute('''
        CREATE TABLE WorkoutSet (
          id TEXT PRIMARY KEY,
          workoutExerciseId TEXT NOT NULL,
          setIndex INTEGER NOT NULL,
          targetReps INTEGER,
          targetWeight REAL,
          targetRestSeconds INTEGER,
          targetDurationSeconds INTEGER,
          targetDifficulty INTEGER,
          actualReps INTEGER,
          actualWeight REAL,
          actualDurationSeconds INTEGER,
          actualDifficulty INTEGER,
          isCompleted INTEGER DEFAULT 0, -- 0 for false, 1 for true
          kind TEXT NOT NULL DEFAULT 'normal', -- warmUp, normal, windDown
          startReps INTEGER, -- of a running workout, from last time
          startWeight REAL,
          changedReps INTEGER, -- entered ahead for a set not logged yet
          changedWeight REAL,
          FOREIGN KEY (workoutExerciseId) REFERENCES WorkoutExercise (id) ON DELETE CASCADE
        )
      ''');

      await _createWorkoutAchievementTable(db);
      await _createChildLookupIndexes(db);
      await ExerciseSwitchService.createTable(db);
      await RedesignMigration.addColumns(db);

      // Insert default muscle groups
      _logger.info('Inserting default muscle groups');
      final muscleGroups = MuscleGroup.values.map((e) => e.name).toList();

      for (final muscleGroup in muscleGroups) {
        await db.insert('MuscleGroup', {'name': muscleGroup});
      }
      _logger.info('Inserted ${muscleGroups.length} muscle groups');

      await BundledExercises.sync(db);
      // After the exercises, so that the plate machines are marked.
      await RedesignMigration.addRunningColumns(db);
      await RedesignMigration.addDumbbellColumns(db);
      await _addColumnIfMissing(db, 'UserData', _restSoundColumn);
      await GymMigration.run(db);
      await _addColumnIfMissing(db, 'Gym', _highestLevelColumn);

      _logger.info('Database creation completed successfully');
    } catch (e) {
      _logger.severe('Error during database creation: $e');
      rethrow;
    }
  }

  static const _highestLevelColumn = 'highestLevel INTEGER NOT NULL DEFAULT 20';

  /// Off at first, also for a profile from before.
  static const _restSoundColumn = 'restSound INTEGER NOT NULL DEFAULT 0';

  // Handle database upgrades
  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    _logger.warning(
      'Upgrading database from version $oldVersion to $newVersion',
    );

    try {
      if (oldVersion < 2) {
        _logger.info('Applying version 2 upgrades');
        // Add new columns to Workouts table
        await db.execute(
          'ALTER TABLE Workout ADD COLUMN status INTEGER DEFAULT 0',
        );
        await db.execute('ALTER TABLE Workout ADD COLUMN templateId TEXT');
        await db.execute('ALTER TABLE Workout ADD COLUMN startedAt TEXT');
        await db.execute('ALTER TABLE Workout ADD COLUMN completedAt TEXT');

        // Add new columns to WorkoutSets table
        await db.execute(
          'ALTER TABLE WorkoutSet ADD COLUMN actualReps INTEGER',
        );
        await db.execute('ALTER TABLE WorkoutSet ADD COLUMN actualWeight REAL');
        await db.execute(
          'ALTER TABLE WorkoutSet ADD COLUMN isCompleted INTEGER DEFAULT 0',
        );

        // Update existing WorkoutSets to set isCompleted to 0 (false) for all existing records
        await db.rawUpdate(
          'UPDATE WorkoutSet SET isCompleted = 0 WHERE isCompleted IS NULL',
        );
        _logger.info('Version 2 upgrades completed');
      }

      if (oldVersion < 3) {
        _logger.info('Applying version 3 upgrades');
        // Create new tables for full schema implementation
        // Create MuscleGroup table
        await db.execute('''
          CREATE TABLE IF NOT EXISTS MuscleGroup (
            name TEXT PRIMARY KEY
          )
        ''');

        // Create Exercise table
        await db.execute('''
          CREATE TABLE IF NOT EXISTS Exercise (
            slug TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            primaryMuscleGroup TEXT NOT NULL,
            secondaryMuscleGroups TEXT, -- JSON encoded list
            instructions TEXT, -- JSON encoded list
            equipment TEXT,
            image TEXT,
            animation TEXT,
            muscleActivation TEXT, -- JSON encoded muscle intensity map
            exerciseIntensity REAL DEFAULT 1.0,
            isBodyWeightExercise INTEGER DEFAULT 0, -- 0 for false, 1 for true
            isCustom INTEGER DEFAULT 0, -- 0 for bundled, 1 for user-created
            type TEXT NOT NULL DEFAULT 'strength',
            FOREIGN KEY (primaryMuscleGroup) REFERENCES MuscleGroup (name)
          )
        ''');

        // Create UserData table
        await db.execute('''
          CREATE TABLE IF NOT EXISTS UserData (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            birthdate TEXT NOT NULL, -- ISO8601 string
            gender TEXT NOT NULL DEFAULT 'ratherNotSay',
            units TEXT NOT NULL DEFAULT 'metric',
            createdAt TEXT NOT NULL, -- ISO8601 string
            theme TEXT NOT NULL DEFAULT 'system'
          )
        ''');

        // Create WeightEntry table
        await db.execute('''
          CREATE TABLE IF NOT EXISTS WeightEntry (
            id TEXT PRIMARY KEY,
            userDataId TEXT NOT NULL,
            timestamp TEXT NOT NULL, -- ISO8601 string
            value REAL NOT NULL,
            FOREIGN KEY (userDataId) REFERENCES UserData (id) ON DELETE CASCADE
          )
        ''');

        // Add missing columns to Workout table
        try {
          await db.execute('ALTER TABLE Workout ADD COLUMN description TEXT');
          _logger.info('Added description column to Workout table');
        } catch (e) {
          _logger.info('Description column already exists in Workout table');
        }

        // Insert default muscle groups if they don't exist
        final muscleGroups = MuscleGroup.values.map((e) => e.name).toList();

        for (final muscleGroup in muscleGroups) {
          await db.insert('MuscleGroup', {
            'name': muscleGroup,
          }, conflictAlgorithm: ConflictAlgorithm.ignore);
        }
        _logger.info('Version 3 upgrades completed');
      }

      if (oldVersion < 4) {
        _logger.info('Applying version 4 upgrades');
        // Create WorkoutTemplate table
        await db.execute('''
          CREATE TABLE IF NOT EXISTS WorkoutTemplate (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            description TEXT,
            iconCodePoint INTEGER,
            colorValue INTEGER,
            folderId TEXT,
            notes TEXT,
            lastUsed TEXT, -- ISO8601 string
            orderIndex INTEGER,
            FOREIGN KEY (folderId) REFERENCES WorkoutFolder (id) ON DELETE SET NULL
          )
        ''');

        // Add workoutTemplateId column to WorkoutExercise table
        try {
          await db.execute(
            'ALTER TABLE WorkoutExercise ADD COLUMN workoutTemplateId TEXT',
          );
          _logger.info(
            'Added workoutTemplateId column to WorkoutExercise table',
          );
        } catch (e) {
          _logger.info(
            'workoutTemplateId column already exists in WorkoutExercise table',
          );
        }

        // Update workoutId column to be nullable (this is a schema change that requires recreation)
        // For existing data, we'll keep workoutId as NOT NULL since existing records should have it
        _logger.info(
          'WorkoutExercise table schema updated for template support',
        );
        _logger.info('Version 4 upgrades completed');
      }

      if (oldVersion < 5) {
        _logger.info('Applying version 5 upgrades');
        // Add equipment column to Exercise table if it doesn't exist
        try {
          await db.execute('ALTER TABLE Exercise ADD COLUMN equipment TEXT');
          _logger.info('Added equipment column to Exercise table');
        } catch (e) {
          _logger.info('equipment column already exists in Exercise table');
        }
        _logger.info('Version 5 upgrades completed');
      }

      if (oldVersion < 6) {
        _logger.info('Applying version 6 upgrades');
        // Recreate Exercise table with proper schema and re-seed data
        _logger.info(
          'Recreating Exercise table for proper bodyweight handling',
        );
        try {
          // Drop the existing Exercise table
          await db.execute('DROP TABLE IF EXISTS Exercise');

          // Recreate the Exercise table with the correct schema
          await db.execute('''
            CREATE TABLE Exercise (
              slug TEXT PRIMARY KEY,
              name TEXT NOT NULL,
              primaryMuscleGroup TEXT NOT NULL,
              secondaryMuscleGroups TEXT, -- JSON encoded list
              instructions TEXT, -- JSON encoded list
              equipment TEXT,
              image TEXT,
              animation TEXT,
              muscleActivation TEXT, -- JSON encoded muscle intensity map
              exerciseIntensity REAL DEFAULT 1.0,
              isBodyWeightExercise INTEGER DEFAULT 0, -- 0 for false, 1 for true
              isCustom INTEGER DEFAULT 0, -- 0 for bundled, 1 for user-created
              type TEXT NOT NULL DEFAULT 'strength',
              FOREIGN KEY (primaryMuscleGroup) REFERENCES MuscleGroup (name)
            )
          ''');

          // Version 16 fills the table again.
          _logger.info('Exercise table recreated successfully');
        } catch (e) {
          _logger.severe('Error during Exercise table recreation: $e');
          rethrow;
        }
        _logger.info('Version 6 upgrades completed');
      }

      if (oldVersion < 7) {
        _logger.info('Applying version 7 upgrades');
        try {
          await db.execute('ALTER TABLE Workout ADD COLUMN mood INTEGER');
          _logger.info('Added mood column to Workout table');
        } catch (e) {
          _logger.info('mood column already exists in Workout table');
        }
        _logger.info('Version 7 upgrades completed');
      }

      if (oldVersion < 8) {
        _logger.info('Applying version 8 upgrades');
        try {
          await db.execute(
            'ALTER TABLE WorkoutFolder ADD COLUMN parentFolderId TEXT',
          );
          _logger.info('Added parentFolderId column to WorkoutFolder table');
        } catch (e) {
          _logger.info(
            'parentFolderId column already exists in WorkoutFolder table',
          );
        }
        try {
          await db.execute(
            'ALTER TABLE WorkoutFolder ADD COLUMN depth INTEGER NOT NULL DEFAULT 0',
          );
          _logger.info('Added depth column to WorkoutFolder table');
        } catch (e) {
          _logger.info('depth column already exists in WorkoutFolder table');
        }
        await db.rawUpdate(
          'UPDATE WorkoutFolder SET depth = 0 WHERE depth IS NULL',
        );
        _logger.info('Version 8 upgrades completed');
      }

      if (oldVersion < 9) {
        _logger.info('Applying version 9 upgrades');
        try {
          await db.execute(
            "ALTER TABLE UserData ADD COLUMN gender TEXT NOT NULL DEFAULT 'ratherNotSay'",
          );
          _logger.info('Added gender column to UserData table');
        } catch (e) {
          _logger.info('gender column already exists in UserData table');
        }
        _logger.info('Version 9 upgrades completed');
      }

      if (oldVersion < 10) {
        _logger.info('Applying version 10 upgrades');
        await _createWorkoutAchievementTable(db);
        _logger.info('Version 10 upgrades completed');
      }

      if (oldVersion < 11) {
        _logger.info('Applying version 11 upgrades');
        await _addIsCustomColumnToExercise(db);
        _logger.info('Version 11 upgrades completed');
      }

      if (oldVersion < 12) {
        _logger.info('Applying version 12 upgrades');
        await _addCardioExerciseColumns(db);
        _logger.info('Version 12 upgrades completed');
      }

      if (oldVersion < 13) {
        _logger.info('Applying version 13 upgrades');
        await _addMuscleActivationColumnToExercise(db);
        _logger.info('Version 13 upgrades completed');
      }

      if (oldVersion < 14) {
        _logger.info('Applying version 14 upgrades');
        await _addExerciseIntensityColumnToExercise(db);
        _logger.info('Version 14 upgrades completed');
      }

      if (oldVersion < 15) {
        _logger.info('Applying version 15 upgrades');
        await _createChildLookupIndexes(db);
        _logger.info('Version 15 upgrades completed');
      }

      if (oldVersion < 16) {
        _logger.info('Applying version 16 upgrades');
        await DatabaseRepair.run(db);
        _logger.info('Version 16 upgrades completed');
      }

      if (oldVersion < 17) {
        _logger.info('Applying version 17 upgrades');
        await WeightUnitMigration.run(db);
        _logger.info('Version 17 upgrades completed');
      }

      if (oldVersion < 18) {
        await _addColumnIfMissing(
          db,
          'Exercise',
          'isArchived INTEGER DEFAULT 0',
        );
      }

      if (oldVersion < 19) {
        await RedesignMigration.run(db);
      }

      if (oldVersion < 20) {
        // Databases of the redesign preview already are at version 19.
        await RedesignMigration.addColumns(db);
      }

      if (oldVersion < 21) {
        await RedesignMigration.removeOldColumns(db);
      }

      if (oldVersion < 22) {
        await RedesignMigration.addRunningColumns(db);
      }

      if (oldVersion < 23) {
        await RedesignMigration.addDumbbellColumns(db);
      }

      if (oldVersion < 24) {
        await ExerciseSwitchService.createTable(db);
      }

      if (oldVersion < 25) {
        await _addColumnIfMissing(
          db,
          'WorkoutSet',
          "kind TEXT NOT NULL DEFAULT 'normal'",
        );
      }

      if (oldVersion < 26) {
        for (final (table, column) in const [
          ('WorkoutExercise', "weightWay TEXT NOT NULL DEFAULT 'last'"),
          ('WorkoutExercise', 'topReps INTEGER'),
          ('WorkoutSet', 'startReps INTEGER'),
          ('WorkoutSet', 'startWeight REAL'),
        ]) {
          await _addColumnIfMissing(db, table, column);
        }
      }

      if (oldVersion < 27) {
        await _addColumnIfMissing(db, 'WorkoutSet', 'changedReps INTEGER');
        await _addColumnIfMissing(db, 'WorkoutSet', 'changedWeight REAL');
      }

      if (oldVersion < 29) {
        await _addColumnIfMissing(db, 'UserData', _restSoundColumn);
      }

      // Before the sync, as it adds exercises without a plate switch.
      if (oldVersion < 30) {
        await GymMigration.run(db);
      }

      if (oldVersion < 31) {
        await _addColumnIfMissing(db, 'Gym', _highestLevelColumn);
      }

      // Last, as the sync writes the columns of today.
      if (oldVersion < 28) {
        await BundledExercises.sync(db);
      }

      _logger.info('Database upgrade completed successfully');
    } catch (e) {
      _logger.severe('Error during database upgrade: $e');
      rethrow;
    }
  }

  Future<void> _createWorkoutAchievementTable(Database db) async {
    _logger.info('Creating WorkoutAchievement table');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS WorkoutAchievement (
        id TEXT PRIMARY KEY,
        workoutId TEXT NOT NULL,
        ruleId TEXT NOT NULL,
        type TEXT NOT NULL,
        title TEXT NOT NULL,
        reason TEXT NOT NULL,
        earnedAt TEXT NOT NULL,
        metricsJson TEXT NOT NULL,
        FOREIGN KEY (workoutId) REFERENCES Workout (id) ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_WorkoutAchievement_workoutId
      ON WorkoutAchievement (workoutId)
    ''');
  }

  /// Exercises are read by their workout or template, and sets by their
  /// exercise.
  Future<void> _createChildLookupIndexes(Database db) async {
    for (final (table, column) in [
      ('WorkoutSet', 'workoutExerciseId'),
      ('WorkoutExercise', 'workoutId'),
      ('WorkoutExercise', 'workoutTemplateId'),
    ]) {
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_${table}_$column ON $table ($column)',
      );
    }
  }

  Future<void> _addIsCustomColumnToExercise(Database db) async {
    try {
      await db.execute(
        'ALTER TABLE Exercise ADD COLUMN isCustom INTEGER DEFAULT 0',
      );
      _logger.info('Added isCustom column to Exercise table');
    } catch (e) {
      _logger.info('isCustom column already exists in Exercise table');
    }
    await db.rawUpdate(
      'UPDATE Exercise SET isCustom = 0 WHERE isCustom IS NULL',
    );
  }

  Future<void> _addCardioExerciseColumns(Database db) async {
    await _addColumnIfMissing(
      db,
      'Exercise',
      "type TEXT NOT NULL DEFAULT 'strength'",
    );
    await _addColumnIfMissing(
      db,
      'WorkoutSet',
      'targetDurationSeconds INTEGER',
    );
    await _addColumnIfMissing(db, 'WorkoutSet', 'targetDifficulty INTEGER');
    await _addColumnIfMissing(
      db,
      'WorkoutSet',
      'actualDurationSeconds INTEGER',
    );
    await _addColumnIfMissing(db, 'WorkoutSet', 'actualDifficulty INTEGER');
    await db.rawUpdate(
      "UPDATE Exercise SET type = 'strength' WHERE type IS NULL OR type = ''",
    );
  }

  Future<void> _addMuscleActivationColumnToExercise(Database db) async {
    await _addColumnIfMissing(db, 'Exercise', 'muscleActivation TEXT');
  }

  Future<void> _addExerciseIntensityColumnToExercise(Database db) async {
    await _addColumnIfMissing(
      db,
      'Exercise',
      'exerciseIntensity REAL DEFAULT 1.0',
    );
    await db.rawUpdate(
      'UPDATE Exercise SET exerciseIntensity = 1.0 WHERE exerciseIntensity IS NULL',
    );
  }

  Future<void> _addColumnIfMissing(
    Database db,
    String tableName,
    String columnDefinition,
  ) async {
    final columnName = columnDefinition.split(' ').first;
    try {
      await db.execute('ALTER TABLE $tableName ADD COLUMN $columnDefinition');
      _logger.info('Added $columnName column to $tableName table');
    } catch (e) {
      _logger.info('$columnName column already exists in $tableName table');
    }
  }

  /// Closes the database if it is open. The next access opens it again.
  Future<void> close() async {
    final opening = _database;
    if (opening == null) {
      return;
    }
    _database = null;
    final Database database;
    try {
      database = await opening;
    } catch (_) {
      return; // It never opened.
    }
    await database.close();
    _logger.info('Database connection closed');
  }
}
