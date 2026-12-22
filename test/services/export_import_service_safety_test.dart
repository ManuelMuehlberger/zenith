// These tests write real database files. The CI runner's disk can stall long
// enough to pass the default 30 seconds.
@Timeout(Duration(minutes: 2))
library;

import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:zenith/services/database_helper.dart';
import 'package:zenith/services/export_import_service.dart';
import 'package:zenith/services/live_workout_notification_service.dart';
import 'package:zenith/services/workout_service.dart';
import 'package:zenith/services/workout_session_service.dart';

/// Import tests against real SQLite files, so that "existing data is intact"
/// means what the app would actually read back.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory sandbox;
  late Directory documents;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
  });

  setUp(() async {
    sandbox = Directory.systemTemp.createTempSync('zenith_import');
    documents = Directory('${sandbox.path}/documents')..createSync();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => documents.path,
        );
    final db = await DatabaseHelper().database;
    await db.insert('Workout', {'id': 'existing', 'name': 'Existing'});
  });

  tearDown(() async {
    await DatabaseHelper().close();
    sandbox.deleteSync(recursive: true);
  });

  Future<List<String>> workoutIds() async {
    final db = await DatabaseHelper().database;
    final rows = await db.query('Workout', orderBy: 'id');
    return [for (final row in rows) row['id']! as String];
  }

  ExportImportService serviceFor(String pickedPath) {
    return ExportImportService.withDependencies(
      databaseHelper: DatabaseHelper(),
      pickFile: ({required type}) async =>
          _PickedFile('picked.db', path: pickedPath),
    );
  }

  /// Copies the live database and lets [change] turn it into another backup.
  Future<String> backupOfLiveDatabase(
    Future<void> Function(Database db) change,
  ) async {
    await DatabaseHelper().close();
    final path = '${sandbox.path}/backup.db';
    File(await DatabaseHelper().databasePath).copySync(path);
    final db = await openDatabase(path, singleInstance: false);
    await change(db);
    await db.close();
    return path;
  }

  Future<String> foreignDatabase(int version, List<String> statements) async {
    final path = '${sandbox.path}/foreign.db';
    final db = await openDatabase(path, singleInstance: false);
    for (final statement in statements) {
      await db.execute(statement);
    }
    await db.execute('PRAGMA user_version = $version');
    await db.close();
    return path;
  }

  Future<void> expectRejected(String pickedPath) async {
    await expectLater(
      serviceFor(pickedPath).importData(),
      throwsA(isA<Exception>()),
    );
    expect(await workoutIds(), ['existing']);
  }

  test('after an import the services show the imported data', () async {
    SharedPreferences.setMockInitialValues({});
    WorkoutSessionService.instance.notificationService = _NoNotifications();
    await WorkoutService.instance.loadData();
    final path = await backupOfLiveDatabase((db) async {
      await db.delete('Workout');
      await db.insert('Workout', {'id': 'restored', 'name': 'Restored'});
    });

    await serviceFor(path).importData();

    expect(WorkoutService.instance.workouts.map((w) => w.id), ['restored']);
  });

  test('a backup can replace a live database that is damaged', () async {
    final path = await backupOfLiveDatabase((db) async {});
    File(
      await DatabaseHelper().databasePath,
    ).writeAsStringSync('damaged' * 500);

    await serviceFor(path).importData();

    expect(await workoutIds(), ['existing']);
  });

  test('a file that is not a database leaves existing data intact', () async {
    final junk = File('${sandbox.path}/holiday.jpg')
      ..writeAsStringSync('not a database' * 500);

    await expectRejected(junk.path);
  });

  test('a database from another app leaves existing data intact', () async {
    final path = await foreignDatabase(3, [
      'CREATE TABLE Workout (id TEXT PRIMARY KEY, name TEXT)',
      'CREATE TABLE Note (id TEXT PRIMARY KEY)',
    ]);

    await expectRejected(path);
  });

  test('a backup from a newer version leaves existing data intact', () async {
    final path = await backupOfLiveDatabase((db) async {
      final version = await db.getVersion();
      await db.delete('Workout');
      await db.setVersion(version + 1);
    });

    await expectRejected(path);
  });

  test('a failed copy leaves existing data intact', () async {
    await expectRejected('${sandbox.path}/missing.db');
  });

  test('a backup that cannot be upgraded is rolled back', () async {
    // Passes the checks, then fails in the version 10 upgrade because the
    // achievement table it finds has no workoutId column.
    final path = await foreignDatabase(9, [
      for (final table in [
        'Workout',
        'WorkoutExercise',
        'WorkoutSet',
        'WorkoutFolder',
        'WorkoutTemplate',
        'MuscleGroup',
        'Exercise',
        'UserData',
        'WeightEntry',
        'WorkoutAchievement',
      ])
        'CREATE TABLE $table (id TEXT PRIMARY KEY)',
    ]);

    await expectRejected(path);
  });

  test('the old data stays on disk if it cannot be put back', () async {
    final path = await backupOfLiveDatabase((db) async {});
    final databasePath = await DatabaseHelper().databasePath;
    final service = ExportImportService.withDependencies(
      databaseHelper: _UnrestorableDatabaseHelper(databasePath),
      pickFile: ({required type}) async => _PickedFile('picked.db', path: path),
    );

    await expectLater(service.importData(), throwsA(anything));

    expect(File('$databasePath.backup').existsSync(), isTrue);
    Directory(databasePath).deleteSync(recursive: true);
  });

  test('a valid backup replaces the data and leaves no extra files', () async {
    final path = await backupOfLiveDatabase((db) async {
      await db.delete('Workout');
      await db.insert('Workout', {'id': 'restored', 'name': 'Restored'});
    });

    expect(await serviceFor(path).importData(), isTrue);

    expect(await workoutIds(), ['restored']);
    expect(documents.listSync().map((file) => file.uri.pathSegments.last), [
      'workout_tracker.db',
    ]);
  });
}

class _NoNotifications extends Fake implements NotificationServiceAPI {
  @override
  Future<void> stopService() async {}
}

/// Fails to open the imported database and leaves a directory in its place, so
/// that the old database cannot be moved back either. Later calls succeed.
class _UnrestorableDatabaseHelper extends Fake implements DatabaseHelper {
  _UnrestorableDatabaseHelper(this.path);

  final String path;
  var _failed = false;

  @override
  Future<String> get databasePath async => path;

  @override
  Future<void> close() async {}

  @override
  Future<Database> get database async {
    if (_failed) {
      return _UnusedDatabase();
    }
    _failed = true;
    File(path).deleteSync();
    File('$path/blocker').createSync(recursive: true);
    throw StateError('cannot open');
  }
}

class _UnusedDatabase extends Fake implements Database {}

final class _PickedFile extends PlatformFile {
  _PickedFile(this.name, {required this.path});

  @override
  final String name;

  @override
  final String? path;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
