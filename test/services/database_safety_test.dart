import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:zenith/services/database_helper.dart';
import 'package:zenith/services/database_safety.dart';
import 'package:zenith/services/export_import_service.dart';

import '../helpers/test_database.dart';

void main() {
  useTestDatabase();

  late Directory sandbox;
  late String documents;
  late DatabaseFiles files;

  setUp(() async {
    sandbox = Directory.systemTemp.createTempSync('zenith_safety');
    documents = (await getApplicationDocumentsDirectory()).path;
    files = DatabaseFiles(await DatabaseHelper().databasePath);
  });
  tearDown(() => sandbox.deleteSync(recursive: true));

  /// A database with a profile of [name], as its only content that counts.
  Future<void> profile(String name) async {
    final db = await DatabaseHelper().database;
    await db.delete('UserData');
    await db.insert('UserData', {
      'id': 'me',
      'name': name,
      'createdAt': '2026-01-01',
    });
    await DatabaseHelper().close();
  }

  Future<String?> nameIn(String path) async {
    final db = await openDatabase(path, singleInstance: false);
    final rows = await db.query('UserData');
    await db.close();
    return rows.isEmpty ? null : rows.single['name']! as String;
  }

  group('the copy of the last good start', () {
    test('is only made of a good database with a profile', () async {
      await files.protect();
      expect(File(files.lastGood).existsSync(), isFalse);

      await (await DatabaseHelper().database).query('UserData');
      await DatabaseHelper().close();
      await files.protect();
      expect(File(files.lastGood).existsSync(), isFalse);

      await profile('Sam');
      await files.protect();
      expect(await nameIn(files.lastGood), 'Sam');
      expect(documents, isNot(contains('.check')));
      expect(File('${files.path}.check').existsSync(), isFalse);

      // Damage keeps the copy as it was, and the file for its owner.
      File(files.path).writeAsStringSync('damaged' * 500);
      await files.protect();
      expect(await nameIn(files.lastGood), 'Sam');
      expect(File(files.path).readAsStringSync(), 'damaged' * 500);
    });

    test('is not replaced by a database with damage inside', () async {
      await profile('Sam');
      await files.protect();
      await profile('Kim');
      // A table page in the middle of the file, the start of it stays whole.
      final db = await DatabaseHelper().database;
      final page =
          (await db.rawQuery(
                "SELECT rootpage FROM sqlite_master WHERE name = 'Exercise'",
              )).single['rootpage']!
              as int;
      final size = (await db.rawQuery(
        'PRAGMA page_size',
      )).single.values.single!;
      await DatabaseHelper().close();
      final bytes = File(files.path).readAsBytesSync();
      final start = (page - 1) * (size as int);
      bytes.fillRange(start, start + size, 0x5A);
      File(files.path).writeAsBytesSync(bytes);

      await files.protect();

      expect(await nameIn(files.lastGood), 'Sam');
      expect(File(files.path).readAsBytesSync(), bytes);
    });

    test('comes back for a database that is gone', () async {
      await profile('Sam');
      await files.protect();
      File(files.path).deleteSync();

      await files.protect();

      expect(await nameIn(files.path), 'Sam');
      expect(await nameIn(files.lastGood), 'Sam');
    });

    test('comes back for a database that was started empty', () async {
      await profile('Sam');
      await files.protect();
      File(files.path).deleteSync();
      await DatabaseHelper().database;
      await DatabaseHelper().close();

      await files.protect();

      expect(await nameIn(files.path), 'Sam');
    });

    test('is replaced after a restore, also without a profile', () async {
      await profile('Sam');
      await files.protect();
      final db = await DatabaseHelper().database;
      await db.delete('UserData');
      await DatabaseHelper().close();

      await files.replaceLastGood();

      expect(File(files.lastGood).existsSync(), isFalse);
    });
  });

  group('a restore that was killed', () {
    late String picked;

    /// The documents folder as it was at each step of a restore.
    late List<Directory> killed;

    void copy(Directory from, Directory to) {
      to.createSync(recursive: true);
      for (final entry in from.listSync()) {
        final name = entry.uri.pathSegments.lastWhere((s) => s.isNotEmpty);
        if (entry is Directory) {
          copy(entry, Directory('${to.path}/$name'));
        } else {
          (entry as File).copySync('${to.path}/$name');
        }
      }
    }

    void snapshot() {
      final to = Directory('${sandbox.path}/killed/${killed.length}');
      copy(Directory(documents), to);
      killed.add(to);
    }

    ExportImportService service(String path, {RestoreStep? onStep}) =>
        ExportImportService.withDependencies(
          databaseHelper: DatabaseHelper(),
          tempDirectoryProvider: () => sandbox,
          shareFiles: (shared, {subject}) async {
            File(shared.single.path).copySync(picked);
            return null;
          },
          pickFile: ({required type}) async => _Picked(path),
          reloadServices: () async {},
          onStep: onStep,
        );

    File picture(String name) => File('$documents/exercise_pictures/$name');

    Future<void> own(String slug) async {
      await (await DatabaseHelper().database).insert('Exercise', {
        'slug': slug,
        'name': slug,
        'primaryMuscleGroup': 'Chest',
        'image': '$slug.png',
        'isCustom': 1,
      });
    }

    /// The profile and the picture both exercises show, one for each data.
    Future<String> state() async {
      final db = await DatabaseHelper().database;
      final rows = await db.query('UserData');
      await DatabaseHelper().close();
      return '${rows.single['name']} ${picture('a.png').readAsStringSync()}';
    }

    setUp(() async {
      killed = [];
      picked = '${sandbox.path}/backup.db';
      picture('a.png')
        ..createSync(recursive: true)
        ..writeAsStringSync('new picture');
      await own('a');
      await profile('New');
      await service(picked).exportData();
      picture('a.png').writeAsStringSync('old picture');
      await profile('Old');
    });

    /// Puts the documents folder back to the state of [from].
    Future<void> reset(Directory from) async {
      // An open database would go on to show the files that are replaced.
      await DatabaseHelper().close();
      Directory(documents).deleteSync(recursive: true);
      copy(from, Directory(documents));
    }

    /// Recovers [from] and returns what is there, also after being killed at
    /// each step of the recovery itself.
    Future<String> recovered(Directory from) async {
      final during = <Directory>[];
      await reset(from);
      await files.recover(
        onStep: () {
          final to = Directory('${sandbox.path}/during/${during.length}');
          if (to.existsSync()) to.deleteSync(recursive: true);
          copy(Directory(documents), to);
          during.add(to);
        },
      );
      final result = await state();
      for (final again in during) {
        await reset(again);
        await files.recover();
        expect(await state(), result, reason: 'recovery killed');
        expect(await files.hasLeftovers, isFalse);
      }
      return result;
    }

    test('at any step leaves all of the old or all of the new data', () async {
      await service(picked, onStep: snapshot).importData();
      expect(await state(), 'New new picture');
      expect(killed.length, greaterThan(9));

      final results = <String>[];
      for (final from in killed) {
        results.add(await recovered(from));
        expect(await files.hasLeftovers, isFalse);
        expect(File(files.marker).existsSync(), isFalse);
        expect(File(files.backup).existsSync(), isFalse);
      }

      // Old up to the step at which the restore counts, new from there on.
      final done = results.indexOf('New new picture');
      expect(done, greaterThan(0));
      expect(results.take(done).toSet(), {'Old old picture'});
      expect(results.skip(done).toSet(), {'New new picture'});
    });

    test('at any step keeps the changes of the -journal', () async {
      // What a failed start leaves beside the file: it must go back with it.
      File('${files.path}-wal').writeAsStringSync('');
      await service(picked, onStep: snapshot).importData();

      for (final from in killed) {
        await recovered(from);
      }
    });

    test('at any step of a restore that fails leaves the old data', () async {
      final db = await openDatabase(picked, singleInstance: false);
      await db.execute('DROP TABLE WorkoutAchievement');
      await db.execute('CREATE TABLE WorkoutAchievement (id TEXT PRIMARY KEY)');
      await db.setVersion(9);
      await db.close();

      await expectLater(
        service(picked, onStep: snapshot).importData(),
        throwsA(anything),
      );

      for (final from in killed) {
        expect(await recovered(from), 'Old old picture');
      }
    });

    test('is taken back before the next one', () async {
      await service(picked, onStep: snapshot).importData();
      // The last state before the restore counts.
      var cut = killed.last;
      for (final from in killed) {
        if (File('${from.path}/workout_tracker.db.restoring').existsSync()) {
          cut = from;
        }
      }
      await reset(cut);

      await expectLater(
        service('${sandbox.path}/missing.db').importData(),
        throwsA(isA<FileSystemException>()),
      );

      expect(await state(), 'Old old picture');
    });

    group('by an earlier version, without a marker', () {
      test('gets its old data back if there is no other', () async {
        File(files.path).renameSync(files.backup);

        await files.recover();

        expect(await state(), 'Old old picture');
        expect(await files.hasLeftovers, isFalse);
      });

      test('gets its journal back before it was replaced', () async {
        File(files.path).copySync(files.backup);
        File(files.path).copySync(files.staged);
        File('${files.backup}-journal').writeAsStringSync('');

        await files.recover();

        expect(await state(), 'Old old picture');
        expect(await files.hasLeftovers, isFalse);
      });

      test('loses its old copy only when the data is good', () async {
        File(files.path).copySync(files.backup);
        File(files.path).writeAsStringSync('damaged' * 500);

        await files.recover();

        expect(await nameIn(files.backup), 'Old');
        File(files.backup).copySync(files.path);
        await files.recover();
        expect(File(files.backup).existsSync(), isFalse);
      });

      test('gets back the pictures that are missing', () async {
        final old = File('$documents/exercise_pictures.import/old/b.png')
          ..createSync(recursive: true)
          ..writeAsStringSync('b');
        File(
          '$documents/exercise_pictures.import/old/a.png',
        ).writeAsStringSync('older');

        await files.recover();

        expect(picture('b.png').readAsStringSync(), 'b');
        expect(picture('a.png').readAsStringSync(), 'old picture');
        expect(old.parent.existsSync(), isFalse);
      });
    });
  });
}

final class _Picked extends PlatformFile {
  _Picked(this.path);

  @override
  final String path;

  @override
  Never noSuchMethod(Invocation invocation) => throw UnimplementedError();
}
