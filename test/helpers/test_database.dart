import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:zenith/models/workout.dart';
import 'package:zenith/models/workout_exercise.dart';
import 'package:zenith/models/workout_set.dart';
import 'package:zenith/services/dao/base_dao.dart';
import 'package:zenith/services/database_helper.dart';
import 'package:zenith/services/live_workout_notification_service.dart';
import 'package:zenith/constants/app_constants.dart';
import 'package:zenith/models/user_data.dart';
import 'package:zenith/services/user_service.dart';

/// Gives every test in the file its own empty database, built by the real
/// schema code. Services under test then run against real SQL.
void useTestDatabase() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory documents;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    documents = Directory.systemTemp.createTempSync('zenith_test');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => documents.path,
        );
  });

  tearDown(() async {
    await DatabaseHelper().close();
    documents.deleteSync(recursive: true);
  });
}

/// Number of rows in [table], optionally limited by a [where] clause.
Future<int> countRows(String table, [String where = '1 = 1']) async {
  final db = await DatabaseHelper().database;
  final rows = await db.rawQuery('SELECT COUNT(*) FROM $table WHERE $where');
  return rows.single.values.single! as int;
}

/// Makes every write to [table] fail until the test ends.
Future<void> failWritesTo(String table, {String operation = 'INSERT'}) async {
  final db = await DatabaseHelper().database;
  await db.execute('''
    CREATE TRIGGER fail_$table BEFORE $operation ON $table
    BEGIN SELECT RAISE(ABORT, 'write refused by test'); END
  ''');
}

/// An exercise with one set per entry of [sets]. It belongs to a template
/// unless [workoutId] is given.
WorkoutExercise exerciseWith(
  List<TestSet> sets, {
  String slug = 'bench-press',
  String? workoutId,
  String? templateId,
}) {
  final exercise = WorkoutExercise(
    exerciseSlug: slug,
    workoutId: workoutId,
    workoutTemplateId: workoutId == null ? templateId ?? 'template' : null,
  );
  return exercise.copyWith(
    sets: [
      for (final (index, set) in sets.indexed)
        WorkoutSet(
          workoutExerciseId: exercise.id,
          setIndex: index,
          targetReps: set.goalReps,
          targetWeight: set.goalWeight,
          actualReps: set.reps,
          actualWeight: set.weight,
          isCompleted: set.done,
        ),
    ],
  );
}

typedef TestSet = ({
  int? goalReps,
  double? goalWeight,
  int? reps,
  double? weight,
  bool done,
});

/// A ticked set.
TestSet done(int reps, double weight) =>
    (goalReps: null, goalWeight: null, reps: reps, weight: weight, done: true);

/// A set with values that was never ticked.
TestSet unticked(int reps, double weight) =>
    (goalReps: null, goalWeight: null, reps: reps, weight: weight, done: false);

/// A set with only a goal, as in a template.
TestSet goal(int reps, double weight) =>
    (goalReps: reps, goalWeight: weight, reps: null, weight: null, done: false);

/// A one-hour completed workout.
Workout completedWorkout(
  DateTime startedAt, {
  String? id,
  String name = 'Workout',
  List<WorkoutExercise> exercises = const [],
}) => Workout(
  id: id,
  name: name,
  status: WorkoutStatus.completed,
  startedAt: startedAt,
  completedAt: startedAt.add(const Duration(hours: 1)),
  exercises: exercises,
);

/// Records every call and shows nothing. With [failing], every call throws.
class FakeNotifications implements NotificationServiceAPI {
  FakeNotifications({this.failing = false});

  bool failing;

  /// The name of each call with the exercise and set index it was given.
  final List<(String, int?, int?)> calls = [];

  void Function()? nextSetCallback;

  @override
  bool get isServiceRunning => false;

  @override
  void setNextSetCallback(void Function() callback) =>
      nextSetCallback = callback;

  @override
  Future<void> initialize() => _record('initialize');

  @override
  Future<void> startService(Workout session, int exercise, int set) =>
      _record('start', exercise, set);

  @override
  Future<void> updateNotification(Workout session, int exercise, int set) =>
      _record('update', exercise, set);

  @override
  Future<void> restartServiceIfNeeded(
    Workout? session,
    int exercise,
    int set,
  ) => _record('restart', exercise, set);

  @override
  Future<void> stopService() => _record('stop');

  Future<void> _record(String name, [int? exercise, int? set]) async {
    if (failing) {
      throw StateError('no notifications');
    }
    calls.add((name, exercise, set));
  }
}

/// Makes every read of [table] fail until the test ends.
Future<void> dropTable(String table) async =>
    (await DatabaseHelper().database).execute('DROP TABLE $table');

/// Inserts [model] and reads it back. Every column must be written, except
/// the ones in [unset], so a new column cannot be forgotten in the mapping.
Future<void> expectStoresEveryColumn<T>(
  BaseDao<T> dao,
  T model, {
  String idColumn = 'id',
  Set<String> unset = const {},
}) async {
  final written = dao.toMap(model);
  await dao.insert(model);
  final db = await dao.database;
  final rows = await db.query(
    dao.tableName,
    where: '$idColumn = ?',
    whereArgs: [written[idColumn]],
  );
  final nullColumns = {
    for (final MapEntry(:key, :value) in rows.single.entries)
      if (value == null) key,
  };
  expect(nullColumns, unset);
  expect(dao.toMap(dao.fromMap(rows.single)), written);
}

/// Shows and accepts weights in pounds until the test ends.
void useImperialUnits() {
  UserService.instance.currentProfileForTesting = UserData(
    name: 'Test',
    birthdate: DateTime(1990),
    units: Units.imperial,
    weightHistory: const [],
    createdAt: DateTime(2026),
    theme: 'system',
  );
  addTearDown(UserService.instance.resetForTesting);
}
