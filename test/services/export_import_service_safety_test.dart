import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:zenith/services/database_helper.dart';
import 'package:zenith/services/export_import_service.dart';
import 'package:zenith/services/workout_service.dart';

import '../helpers/test_database.dart';

/// Import tests against real SQLite files, so that "existing data is intact"
/// means what the app would actually read back.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory sandbox;
  late Directory documents;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = quickDatabaseFactory;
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

  group('the file as it is', () {
    late Map<String, List<int>> shared;

    ExportImportService sharing() => ExportImportService.withDependencies(
      databaseHelper: DatabaseHelper(),
      nowProvider: () => DateTime(2026, 12, 30, 14, 5),
      tempDirectoryProvider: () => sandbox,
      shareFiles: (files, {subject}) async {
        for (final file in files) {
          shared[file.name] = File(file.path).readAsBytesSync();
        }
        return null;
      },
    );

    setUp(() => shared = {});

    /// Leaves the database as a killed app does, with a change only in `-wal`.
    Future<String> leaveChangeInWal() async {
      final path = await DatabaseHelper().databasePath;
      final db = await DatabaseHelper().database;
      await db.rawQuery('PRAGMA journal_mode = WAL');
      await db.insert('Workout', {'id': 'late', 'name': 'Late'});
      File(path).copySync('$path.keep');
      File('$path-wal').copySync('$path-wal.keep');
      await DatabaseHelper().close();
      File('$path.keep').renameSync(path);
      File('$path-wal.keep').renameSync('$path-wal');
      return path;
    }

    test('is one file with the changes of the -wal', () async {
      final path = await leaveChangeInWal();
      final before = File(path).readAsBytesSync();

      expect(await sharing().exportDatabaseFile(), isTrue);

      expect(shared.keys.single, 'zenith_backup_2026-12-30_14-05.db');
      expect(File(path).readAsBytesSync(), before);
      final copy = File('${sandbox.path}/shared.db')
        ..writeAsBytesSync(shared.values.single);
      final db = await openDatabase(copy.path, singleInstance: false);
      final rows = await db.query('Workout', orderBy: 'id');
      await db.close();
      expect(rows.map((row) => row['id']), ['existing', 'late']);
    });

    test('is shared untouched when it is no database', () async {
      await DatabaseHelper().close();
      final path = await DatabaseHelper().databasePath;
      File(path).writeAsStringSync('not a database at all');

      await sharing().exportDatabaseFile();

      expect(shared.values.single, File(path).readAsBytesSync());
      File(path).deleteSync();
    });

    test('keeps the -wal beside a file that cannot be read', () async {
      await DatabaseHelper().close();
      final path = await DatabaseHelper().databasePath;
      File(path).writeAsStringSync('not a database at all');
      File('$path-wal').writeAsStringSync('the last changes');

      await sharing().exportDatabaseFile();

      expect(shared.keys.map((name) => name.split('.').last).toSet(), {
        'db',
        'db-wal',
      });
      expect(shared.values.last, 'the last changes'.codeUnits);
      File(path).deleteSync();
      File('$path-wal').deleteSync();
    });
  });

  test('after an import the services show the imported data', () async {
    SharedPreferences.setMockInitialValues({});
    await WorkoutService.instance.loadData();
    final path = await backupOfLiveDatabase((db) async {
      await db.delete('Workout');
      await db.insert('Workout', {'id': 'restored', 'name': 'Restored'});
    });

    await serviceFor(path).importData();

    expect(WorkoutService.instance.workouts.map((w) => w.id), ['restored']);
  });

  test('going back to a copy keeps the copy and all pictures', () async {
    final db = await DatabaseHelper().database;
    await db.insert('Workout', {
      'id': 'later',
      'name': 'Later',
      'coverImage': 'cover_later.jpg',
    });
    final cover = File('${documents.path}/exercise_pictures/cover_later.jpg')
      ..createSync(recursive: true);
    final copy = await backupOfLiveDatabase((db) async {
      await db.delete('Workout', where: "id = 'later'");
    });
    expect(await workoutIds(), ['existing', 'later']);

    await serviceFor('none').goBackTo(copy);

    expect(await workoutIds(), ['existing']);
    expect(File(copy).existsSync(), isTrue);
    expect(cover.existsSync(), isTrue);

    // A copy that is damaged changes nothing.
    File(copy).writeAsBytesSync(File(copy).readAsBytesSync().sublist(0, 5000));
    await expectLater(
      serviceFor('none').goBackTo(copy),
      throwsA(isA<BackupRejectedException>()),
    );
    expect(await workoutIds(), ['existing']);
  });

  test('a backup that is written here is compared like a picked one', () async {
    final service = serviceFor('none');
    final staged = '${await DatabaseHelper().databasePath}.import';
    final opened = await service.openWritten((path) async {
      final db = await openDatabase(path, singleInstance: false);
      expect(await db.query('Workout'), hasLength(1));
      await db.insert('Workout', {'id': 'old', 'name': 'Old', 'status': 2});
      await db.close();
    }, savedAt: DateTime(2026, 3));
    expect(opened.contents.onlyInBackup, 1);
    expect(opened.contents.savedAt, DateTime(2026, 3));
    expect(await workoutIds(), ['existing']);
    await opened.close();
    expect(File(staged).existsSync(), isFalse);

    // One that is no database, or cannot be written, is refused.
    for (final (write, error) in [
      (
        (String path) async => File(path).writeAsStringSync('no database'),
        isA<BackupRejectedException>(),
      ),
      ((String path) async => throw const FileSystemException(), isException),
    ]) {
      await expectLater(service.openWritten(write), throwsA(error));
      expect(await workoutIds(), ['existing']);
      expect(File(staged).existsSync(), isFalse);
    }
  });

  test('a backup from before the switches can be restored', () async {
    final db = await DatabaseHelper().database;
    final path = await backupOfLiveDatabase((backup) async {
      await backup.execute('DROP TABLE ExerciseSwitch');
      await backup.setVersion(23);
    });
    expect(db.isOpen, isFalse);

    await serviceFor(path).importData();

    final restored = await DatabaseHelper().database;
    expect(await restored.query('ExerciseSwitch'), isEmpty);
    expect(await workoutIds(), ['existing']);
  });

  test('a new backup without its switches is refused', () async {
    final path = await backupOfLiveDatabase(
      (backup) => backup.execute('DROP TABLE ExerciseSwitch'),
    );

    await expectRejected(path);
  });

  test('a backup can replace a live database that is damaged', () async {
    final path = await backupOfLiveDatabase((db) async {});
    File(
      await DatabaseHelper().databasePath,
    ).writeAsStringSync('damaged' * 500);

    await serviceFor(path).importData();

    expect(await workoutIds(), ['existing']);
  });

  test('a failed restore keeps a damaged file and its journal', () async {
    final path = await backupOfLiveDatabase((db) async {
      await db.execute('DROP TABLE WorkoutAchievement');
      await db.execute('CREATE TABLE WorkoutAchievement (id TEXT PRIMARY KEY)');
      await db.setVersion(9);
    });
    final live = await DatabaseHelper().databasePath;
    File(live).writeAsStringSync('damaged' * 500);
    File('$live-wal').writeAsStringSync('the last changes');

    // The reason of the restore, not of the old file that cannot be opened.
    await expectLater(
      serviceFor(path).importData(),
      throwsA(
        isA<DatabaseException>().having(
          (error) => '$error',
          'reason',
          contains('workoutId'),
        ),
      ),
    );

    expect(File(live).readAsStringSync(), 'damaged' * 500);
    expect(File('$live-wal').readAsStringSync(), 'the last changes');
    File('$live-wal').deleteSync();
    File(live).deleteSync();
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

  test('the journal of an interrupted restore is not applied', () async {
    final picked = await backupOfLiveDatabase(
      (db) => db.insert('Workout', {'id': 'picked', 'name': 'Picked'}),
    );
    // The app is killed while the pictures are taken out of the staged copy:
    // the copy and its journal stay behind.
    final staged = '${await DatabaseHelper().databasePath}.import';
    final other = '${sandbox.path}/other.db';
    File(picked).copySync(other);
    final db = await openDatabase(other, singleInstance: false);
    await db.execute('CREATE TABLE Filler (data BLOB)');
    for (var i = 0; i < 50; i++) {
      await db.execute('INSERT INTO Filler VALUES (zeroblob(4000))');
    }
    await db.execute('PRAGMA cache_size = 1');
    await db.execute('BEGIN');
    await db.execute('DELETE FROM Filler');
    await db.execute("DELETE FROM Workout WHERE id = 'picked'");
    File('$other-journal').copySync('$staged-journal');
    await db.execute('ROLLBACK');
    await db.close();

    await serviceFor(picked).importData();

    expect(await workoutIds(), ['existing', 'picked']);
    expect(File('$staged-journal').existsSync(), isFalse);
  });

  test('after a restore the kept copy is one of the restored data', () async {
    final live = await DatabaseHelper().databasePath;
    // Of the data before the restore.
    File('$live.good').writeAsStringSync('older');
    final path = await backupOfLiveDatabase(
      (db) => db.insert('UserData', {
        'id': 'me',
        'name': 'Sam',
        'createdAt': '2026-01-01',
      }),
    );

    await serviceFor(path).importData();

    final db = await openDatabase('$live.good', singleInstance: false);
    expect((await db.query('UserData')).single['name'], 'Sam');
    await db.close();
  });

  test('a backup of today without the gym is refused', () async {
    final path = await backupOfLiveDatabase(
      (db) => db.execute('DROP TABLE Gym'),
    );

    await expectLater(
      serviceFor(path).importData(),
      throwsA(isA<BackupRejectedException>()),
    );
    expect(await workoutIds(), ['existing']);
  });

  test('a backup of version 21 is restored and upgraded', () async {
    final path = await backupOfLiveDatabase((db) async {
      await db.execute('DROP TABLE PlanDraft');
      for (final column in [
        'restTimer',
        'plateColours',
        'platesOffKg',
        'platesOffLb',
        'dumbbellsKg',
        'restSound',
        'dumbbellsLb',
      ]) {
        await db.execute('ALTER TABLE UserData DROP COLUMN $column');
      }
      await db.execute('ALTER TABLE Exercise DROP COLUMN loadsPlates');
      await db.insert('Workout', {'id': 'older', 'name': 'Older'});
      await db.setVersion(21);
    });

    await serviceFor(path).importData();

    expect(await workoutIds(), ['existing', 'older']);
    final db = await DatabaseHelper().database;
    expect(await db.getVersion(), DatabaseHelper.schemaVersion);
    expect(await db.query('PlanDraft'), isEmpty);
  });

  test('a backup from before the rest sound keeps it off', () async {
    final path = await backupOfLiveDatabase((db) async {
      await db.insert('UserData', {
        'id': 'u',
        'name': 'Sam',
        'createdAt': '2026-01-01',
        'vibrate': 0,
      });
      await db.execute('ALTER TABLE UserData DROP COLUMN restSound');
      await db.setVersion(28);
    });

    await serviceFor(path).importData();

    final db = await DatabaseHelper().database;
    final user = (await db.query('UserData')).single;
    expect((user['vibrate'], user['restSound']), (0, 0));
  });

  test('a backup of version 22 brings its unsaved changes', () async {
    final path = await backupOfLiveDatabase(
      (db) => db.insert('PlanDraft', {
        'planId': 'p',
        'content': '{}',
        'changedAt': '2026-01-01',
      }),
    );

    await serviceFor(path).importData();

    final db = await DatabaseHelper().database;
    expect((await db.query('PlanDraft')).single['planId'], 'p');
  });

  test('a backup of version 22 without its table is refused', () async {
    final path = await backupOfLiveDatabase(
      (db) => db.execute('DROP TABLE PlanDraft'),
    );

    await expectRejected(path);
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
