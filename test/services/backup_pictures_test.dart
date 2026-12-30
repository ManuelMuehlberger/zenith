import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:zenith/services/backup_pictures.dart';
import 'package:zenith/services/database_helper.dart';
import 'package:zenith/services/export_import_service.dart';

import '../helpers/pictures.dart';
import '../helpers/test_database.dart';
import '../helpers/version18.dart';

/// Backups with the pictures of own exercises, on real database and picture
/// files.
void main() {
  useTestDatabase();

  late Directory sandbox;
  late String documents;
  late String backup;
  late ExportImportService service;
  String? picked;

  setUp(() async {
    sandbox = Directory.systemTemp.createTempSync('zenith_pictures');
    documents = (await getApplicationDocumentsDirectory()).path;
    backup = '${sandbox.path}/backup.db';
    picked = backup;
    service = ExportImportService.withDependencies(
      databaseHelper: DatabaseHelper(),
      tempDirectoryProvider: () => sandbox,
      shareFiles: (files, {subject}) async {
        File(files.single.path).copySync(backup);
        return null;
      },
      pickFile: ({required type}) async => _Picked(picked!),
      reloadServices: () async {},
    );
  });
  tearDown(() => sandbox.deleteSync(recursive: true));

  Directory folder() => Directory('$documents/exercise_pictures');

  List<String> names() => folder().existsSync()
      ? ([for (final file in folder().listSync()) file.uri.pathSegments.last]
          ..sort())
      : [];

  File picture(String name, List<int> bytes) => File('${folder().path}/$name')
    ..createSync(recursive: true)
    ..writeAsBytesSync(bytes);

  List<int> bytesOf(String name) =>
      File('${folder().path}/$name').readAsBytesSync();

  /// More than three parts, with bytes that show a wrong order.
  final large = Uint8List.fromList(
    List.generate(7 * BackupPictures.partSize + 77, (i) => (i ~/ 1000) % 251),
  );

  Future<void> own(String slug, String image, {bool deleted = false}) async {
    await (await DatabaseHelper().database).insert('Exercise', {
      'slug': slug,
      'name': slug,
      'primaryMuscleGroup': 'Chest',
      'image': image,
      'isCustom': 1,
      'isArchived': deleted ? 1 : 0,
    });
  }

  Future<Map<String, String>> images() async {
    final rows = await (await DatabaseHelper().database).query(
      'Exercise',
      where: 'isCustom = 1',
    );
    return {
      for (final row in rows) row['slug']! as String: row['image']! as String,
    };
  }

  Future<List<String>> tables(String path) async {
    final database = await openDatabase(path, singleInstance: false);
    final rows = await database.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table'",
    );
    await database.close();
    return [for (final row in rows) row['name']! as String];
  }

  Future<void> change(Future<void> Function(Database db) edit) async {
    final database = await openDatabase(backup, singleInstance: false);
    await edit(database);
    await database.close();
  }

  Future<void> clearData() async {
    await (await DatabaseHelper().database).delete(
      'Exercise',
      where: 'isCustom = 1',
    );
    if (folder().existsSync()) folder().deleteSync(recursive: true);
  }

  /// Everything a failed restore must leave alone.
  Future<Object> state() async => [
    await images(),
    {
      for (final name in names())
        if (File('${folder().path}/$name').existsSync())
          name: File('${folder().path}/$name').readAsBytesSync(),
    },
  ];

  void expectNothingLeft() => expect(
    [
        for (final file in Directory(documents).listSync())
          file.uri.pathSegments.lastWhere((part) => part.isNotEmpty),
      ]
      ..remove('exercise_pictures')
      // The copy of the restored data.
      ..remove('workout_tracker.db.good'),
    ['workout_tracker.db'],
  );

  test('the pictures come back on a phone without them', () async {
    picture('small.png', [1, 2, 3]);
    picture('large.jpg', large);
    picture('empty.png', []);
    picture('deleted.png', [4]);
    picture('unused.png', [5]);
    await own('small', 'small.png');
    await own('twice', 'small.png');
    await own('large', 'large.jpg');
    await own('empty', 'empty.png');
    await own('missing', 'gone.png');
    // It can be brought back with its picture.
    await own('deleted', 'deleted.png', deleted: true);

    await service.exportData();

    final database = await openDatabase(backup, singleInstance: false);
    final parts = await database.rawQuery(
      'SELECT name, count(*) AS parts, max(length(data)) AS longest '
      'FROM ${BackupPictures.table} GROUP BY name ORDER BY name',
    );
    await database.close();
    expect(
      [for (final row in parts) '${row['name']} ${row['parts']}'],
      ['deleted.png 1', 'empty.png 1', 'large.jpg 8', 'small.png 1'],
    );
    expect(parts[2]['longest'], BackupPictures.partSize);
    // The live database never has the table.
    expect(
      await tables(await DatabaseHelper().databasePath),
      isNot(contains(BackupPictures.table)),
    );

    final expected = await images();
    await clearData();
    expect(await service.importData(), isTrue);

    expect(await images(), expected);
    expect(names(), ['deleted.png', 'empty.png', 'large.jpg', 'small.png']);
    expect(bytesOf('deleted.png'), [4]);
    expect(bytesOf('small.png'), [1, 2, 3]);
    expect(bytesOf('large.jpg'), large);
    expect(bytesOf('empty.png'), isEmpty);
    final live = await DatabaseHelper().databasePath;
    expect(await tables(live), isNot(contains(BackupPictures.table)));
    // The space of the pictures is given back.
    expect(File(live).lengthSync(), lessThan(large.length));
    expectNothingLeft();
  });

  test('cover pictures of workouts, past ones and drafts come along', () async {
    for (final name in ['plan', 'past', 'draft', 'unused']) {
      picture('cover_$name.jpg', [name.length]);
    }
    final db = await DatabaseHelper().database;
    await db.insert('WorkoutTemplate', {
      'id': 't',
      'name': 'Push',
      'coverImage': 'cover_plan.jpg',
    });
    await db.insert('Workout', {
      'id': 'w',
      'name': 'Push',
      'status': 2,
      'coverImage': 'cover_past.jpg',
    });
    await db.insert('PlanDraft', {
      'planId': 't',
      'content': '{"coverImage":"cover_draft.jpg"}',
      'changedAt': '2026-01-01',
    });
    await service.exportData();
    folder().deleteSync(recursive: true);

    expect(await service.importData(), isTrue);

    expect(names(), ['cover_draft.jpg', 'cover_past.jpg', 'cover_plan.jpg']);
    expect(bytesOf('cover_plan.jpg'), [4]);
  });

  test('no picture of a backup says where it was taken', () async {
    // Stored by an earlier version, or in a backup that one wrote.
    picture('old.jpg', jpegWithPlace());
    await own('old', 'old.jpg');

    await service.exportData();

    final database = await openDatabase(backup, singleInstance: false);
    final packed = await database.query(BackupPictures.table);
    expect(tellsThePlace(packed.single['data']! as Uint8List), isFalse);
    await database.update(BackupPictures.table, {'data': jpegWithPlace()});
    await database.close();
    await clearData();

    await service.importData();

    expect(tellsThePlace(bytesOf('old.jpg')), isFalse);
  });

  test('older paths and lists are found again under a name', () async {
    final absolute = File('${sandbox.path}/Old Photo.JPG')
      ..writeAsBytesSync([1]);
    final listed = File('${sandbox.path}/listed.png')..writeAsBytesSync([2]);
    picture('kept.png', [3]);
    await own('path', absolute.path);
    await own('list', '["/nowhere.png", "file://${listed.path}"]');
    await own('same', listed.path);
    await own('named', '["kept.png"]');
    await own('lost', '/nowhere/lost.png');

    await service.exportData();
    // Another phone has none of these places.
    await clearData();
    absolute.deleteSync();
    listed.deleteSync();
    expect(await service.importData(), isTrue);

    final restored = await images();
    expect(restored['path'], endsWith('.jpg'));
    expect(restored['path'], isNot(contains('/')));
    expect(restored['list'], restored['same']);
    expect(restored['named'], 'kept.png');
    expect(restored['lost'], '/nowhere/lost.png');
    expect(bytesOf(restored['path']!), [1]);
    expect(bytesOf(restored['list']!), [2]);
    expect(bytesOf('kept.png'), [3]);
    expect(names(), hasLength(3));
  });

  test('replaced pictures go only when the restore worked', () async {
    picture('both.png', [1]);
    await own('both', 'both.png');
    await service.exportData();
    picture('both.png', [9]);
    picture('newer.png', [2]);
    picture('stray.png', [3]);
    await own('newer', 'newer.png');

    expect(await service.importData(), isTrue);

    // The backup counts for a name that is there. A file that no replaced
    // exercise named is not touched.
    expect(names(), ['both.png', 'stray.png']);
    expect(bytesOf('both.png'), [1]);
    expectNothingLeft();
  });

  group('a failed restore leaves data and pictures', () {
    setUp(() async {
      picture('a.png', [1]);
      picture('b.png', [2]);
      await own('a', 'a.png');
      await own('b', 'b.png');
      await service.exportData();
      picture('a.png', [7]);
      File('${folder().path}/b.png').deleteSync();
      picture('now.png', [3]);
      await own('now', 'now.png');
    });

    Future<void> expectUnchanged() async {
      final before = await state();
      await expectLater(service.importData(), throwsA(anything));
      expect(await state(), before);
    }

    test('when the backup is refused', () async {
      await change((db) => db.execute('DROP TABLE Workout'));
      await expectUnchanged();
      expectNothingLeft();
    });

    test('when a picture cannot be unpacked', () async {
      await change(
        (db) => db.execute(
          "UPDATE ${BackupPictures.table} SET data = 'text' "
          "WHERE name = 'b.png'",
        ),
      );
      await expectUnchanged();
      expectNothingLeft();
    });

    test('when a picture cannot be put into place', () async {
      // A folder in the way of the second picture, after the first is placed.
      Directory('${folder().path}/b.png').createSync();
      await expectUnchanged();
      expectNothingLeft();
    });

    test('when the database cannot be upgraded', () async {
      await change((db) async {
        await db.execute('DROP TABLE WorkoutAchievement');
        await db.execute(
          'CREATE TABLE WorkoutAchievement (id TEXT PRIMARY KEY)',
        );
        await db.setVersion(9);
      });
      await expectUnchanged();
      expectNothingLeft();
    });
  });

  test('a name never writes outside the pictures folder', () async {
    final outside = '${sandbox.path}/absolute.png';
    final bad = [
      '../up.png',
      '..',
      '.',
      '',
      'a/b.png',
      outside,
      r'a\b.png',
      'nul\u0000.png',
    ];
    picture('good.png', [1]);
    await own('good', 'good.png');
    for (final (index, name) in bad.indexed) {
      await own('bad$index', name);
    }
    await service.exportData();
    await change((db) async {
      for (final name in [...bad, 'nobody.png']) {
        await db.insert(BackupPictures.table, {
          'name': name,
          'part': 0,
          'data': Uint8List.fromList([6]),
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
    await clearData();

    expect(await service.importData(), isTrue);

    expect(names(), ['good.png']);
    expect(File(outside).existsSync(), isFalse);
    expect(File('$documents/up.png').existsSync(), isFalse);
    expectNothingLeft();
  });

  group('added to those of the phone', () {
    setUp(() async {
      await own('a', 'a.png');
      picture('a.png', [1]);
      await service.exportData();
      await emptyTable('Exercise');
    });

    test('they only come when a row wants them, with a free name', () async {
      picture('a.png', [2]);
      picture('a-2.png', [3]);
      final pictures = await BackupPictures.open();

      expect(await pictures.unpackNew(backup, {}, named: {}), isEmpty);
      expect(await pictures.placeNew(), isEmpty);
      expect(await pictures.unpackNew(backup, {'a.png'}, named: {'a-3.png'}), {
        'a.png': 'a-4.png',
      });
      expect(names(), ['a-2.png', 'a.png'], reason: 'not placed yet');
      expect(await pictures.placeNew(), ['a-4.png']);
      expect(bytesOf('a-4.png'), [1]);

      await pictures.undo();
      await pictures.discard();
      expect(names(), ['a-2.png', 'a.png']);
      expect(bytesOf('a.png'), [2]);
    });

    test('the same picture is not kept twice', () async {
      final pictures = await BackupPictures.open();
      expect(await pictures.unpackNew(backup, {'a.png'}, named: {}), isEmpty);
      expect(await pictures.placeNew(), isEmpty);
      await pictures.discard();
      expect(names(), ['a.png']);
    });

    test('a backup without pictures brings none', () async {
      await createVersion18('${sandbox.path}/old.db');
      final pictures = await BackupPictures.open();
      expect(
        await pictures.unpackNew('${sandbox.path}/old.db', {
          'a.png',
        }, named: {}),
        isEmpty,
      );
    });

    group('and left by a run that was cut off', () {
      Future<void> cutOff() async {
        picture('b.png', [2]);
        await (await BackupPictures.open()).noteNew(['a.png', 'b.png']);
      }

      test('go if no row shows them', () async {
        await cutOff();
        await BackupPictures.removeUnplaced(documents, () async => ['b.png']);
        expect(names(), ['b.png']);
      });

      test('stay if the data cannot be read', () async {
        await cutOff();
        await BackupPictures.removeUnplaced(documents, () async => null);
        expect(names(), ['a.png', 'b.png']);
      });

      test('stay if the note was cut off too', () async {
        await cutOff();
        File(
          '$documents/exercise_pictures.import/new.json',
        ).writeAsStringSync('["a.p');
        await BackupPictures.removeUnplaced(
          documents,
          () async => fail('nothing was added yet'),
        );
        expect(names(), ['a.png', 'b.png']);
      });

      test('go once they are no longer shown', () async {
        await cutOff();
        await own('b', 'b.png');
        final path = await DatabaseHelper().databasePath;
        final pictures = await BackupPictures.open();
        await pictures.removeUnused(['a.png', 'b.png'], '$path.missing');
        expect(names(), ['a.png', 'b.png']);
        await pictures.removeUnused(['a.png', 'b.png'], path);
        expect(names(), ['b.png']);
      });
    });
  });

  test('a backup of version 18 without pictures keeps the files', () async {
    picture('mine.png', [1]);
    picture('newer.png', [2]);
    await own('newer', 'newer.png');
    await DatabaseHelper().close();
    await createVersion18(backup, (db) async {
      await db.insert('Exercise', {
        'slug': 'custom-old',
        'name': 'Old',
        'primaryMuscleGroup': 'Chest',
        'image': 'mine.png',
        'isCustom': 1,
      });
    });

    expect(await service.importData(), isTrue);

    expect((await images())['custom-old'], 'mine.png');
    expect(names(), ['mine.png']);
  });

  test('a damaged database is replaced without deleting pictures', () async {
    picture('a.png', [1]);
    await own('a', 'a.png');
    await service.exportData();
    picture('unknown.png', [2]);
    await DatabaseHelper().close();
    final live = await DatabaseHelper().databasePath;
    File(live).writeAsStringSync('damaged' * 500);

    expect(await service.importData(), isTrue);

    expect(names(), ['a.png', 'unknown.png']);
  });

  test('the file of a failed start takes its pictures along', () async {
    picture('a.png', [1]);
    await own('a', 'a.png');
    await dropTable('Workout');

    await service.exportDatabaseFile();

    expect(await tables(backup), contains(BackupPictures.table));
    final live = await DatabaseHelper().databasePath;
    expect(await tables(live), isNot(contains(BackupPictures.table)));
  });
}

final class _Picked extends PlatformFile {
  _Picked(this.path);

  @override
  final String path;

  @override
  Never noSuchMethod(Invocation invocation) => throw UnimplementedError();
}
