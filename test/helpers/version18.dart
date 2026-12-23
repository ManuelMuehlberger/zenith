import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:zenith/models/muscle_group.dart';
import 'package:zenith/services/redesign_migration.dart';

/// The schema as version 18 created it. Keep it as it is: it stands for the
/// databases on the phones of users.
const version18Schema = [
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

/// Writes a version 18 database to [path] and fills it with [fill].
Future<void> createVersion18(
  String path, [
  Future<void> Function(Database db)? fill,
]) async {
  final db = await openDatabase(path, singleInstance: false);
  for (final statement in version18Schema) {
    await db.execute(statement);
  }
  for (final group in MuscleGroup.values) {
    await db.insert('MuscleGroup', {'name': group.name});
  }
  await fill?.call(db);
  await db.setVersion(18);
  await db.close();
}

/// The same as version 20, which the redesign upgraded it to.
Future<void> createVersion20(
  String path, [
  Future<void> Function(Database db)? fill,
]) async {
  await createVersion18(path, fill);
  final db = await openDatabase(path, singleInstance: false);
  await db.transaction(RedesignMigration.run);
  await db.setVersion(20);
  await db.close();
}
