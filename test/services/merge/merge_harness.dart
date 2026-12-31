import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:zenith/services/backup_pictures.dart';
import 'package:zenith/services/database_helper.dart';
import 'package:zenith/services/database_safety.dart';
import 'package:zenith/services/export_import_service.dart';
import 'package:zenith/services/merge/merge_rows.dart';

import '../../helpers/test_database.dart';
import 'merge_fixtures.dart';

/// Every row of every table with its place, as text.
typedef Dump = Map<String, List<String>>;

/// A phone with real database and picture files, and backups to pick.
class MergeHarness {
  late Directory sandbox;
  late String documents;

  /// A database of the current schema with nothing but its fixed lists.
  static Uint8List? _empty;
  static Uint8List? _bare;

  /// What the picker returns, and what is called between the steps.
  String? picked;
  RestoreStep? onStep;

  late final service = ExportImportService.withDependencies(
    databaseHelper: DatabaseHelper(),
    tempDirectoryProvider: () => sandbox,
    nowProvider: () => DateTime(2026, 12, 30, 14, 5),
    shareFiles: (files, {subject}) async {
      picked = '${sandbox.path}/shared/${files.single.name}';
      File(picked!)
        ..createSync(recursive: true)
        ..writeAsBytesSync(File(files.single.path).readAsBytesSync());
      return null;
    },
    pickFile: ({required type}) async =>
        picked == null ? null : _Picked(picked!),
    reloadServices: () async {},
    onStep: () => onStep?.call(),
  );

  Future<void> setUp() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    if (databaseFactoryOrNull == null) {
      sqfliteFfiInit();
      databaseFactory = quickDatabaseFactory;
    }
    SharedPreferences.setMockInitialValues({});
    sandbox = Directory.systemTemp.createTempSync('zenith_merge');
    documents = '${sandbox.path}/documents';
    Directory(documents).createSync();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => documents,
        );
    picked = null;
    onStep = null;
  }

  Future<void> tearDown() async {
    await DatabaseHelper().close();
    sandbox.deleteSync(recursive: true);
  }

  String get live => '$documents/workout_tracker.db';

  DatabaseFiles get files => DatabaseFiles(live);

  Future<Database> get database => DatabaseHelper().database;

  /// With [bundled], the exercises of the app are in it.
  Future<Uint8List> _template({required bool bundled}) async {
    if (_empty == null) {
      await DatabaseHelper().close();
      if (File(live).existsSync()) File(live).deleteSync();
      final db = await database;
      await DatabaseHelper().close();
      expect(db.isOpen, isFalse);
      _empty = File(live).readAsBytesSync();
      final bare = await openDatabase(live, singleInstance: false);
      await bare.delete('Exercise');
      await bare.execute('VACUUM');
      await bare.close();
      _bare = File(live).readAsBytesSync();
      File(live).deleteSync();
    }
    return bundled ? _empty! : _bare!;
  }

  Future<void> _write(String path, Data data, {required bool bundled}) async {
    final bytes = await _template(bundled: bundled);
    File(path).writeAsBytesSync(bytes);
    final db = await openDatabase(path, singleInstance: false);
    await insertAll(db, data.rows);
    await db.close();
  }

  Future<void> insertAll(DatabaseExecutor db, Rows rows) async {
    final batch = db.batch();
    for (final MapEntry(key: table, value: rows) in rows.entries) {
      for (final row in rows) {
        batch.insert(table, row);
      }
    }
    await batch.commit(noResult: true);
  }

  /// Makes [data] what is on the phone.
  Future<void> phoneHas(Data data, {bool bundled = false}) async {
    await _template(bundled: bundled);
    await DatabaseHelper().close();
    await _write(live, data, bundled: bundled);
    await database;
  }

  /// Writes a backup with [data] and [pictures], and picks it.
  Future<String> pick(
    Data data, {
    Map<String, List<int>> pictures = const {},
    bool bundled = false,
    String name = 'zenith_backup_2026-12-03_09-05.db',
  }) async {
    final path = '${sandbox.path}/$name';
    await _write(path, data, bundled: bundled);
    if (pictures.isNotEmpty) {
      final db = await openDatabase(path, singleInstance: false);
      await db.execute(
        'CREATE TABLE ${BackupPictures.table} (name TEXT NOT NULL, '
        'part INTEGER NOT NULL, data BLOB NOT NULL, PRIMARY KEY (name, part))',
      );
      for (final MapEntry(key: name, value: bytes) in pictures.entries) {
        await db.insert(BackupPictures.table, {
          'name': name,
          'part': 0,
          'data': Uint8List.fromList(bytes),
        });
      }
      await db.close();
    }
    return picked = path;
  }

  File picture(String name) => File('$documents/exercise_pictures/$name');

  void phonePicture(String name, List<int> bytes) => picture(name)
    ..createSync(recursive: true)
    ..writeAsBytesSync(bytes);

  void clearPictures() {
    final folder = Directory('$documents/exercise_pictures');
    if (folder.existsSync()) folder.deleteSync(recursive: true);
  }

  Map<String, List<int>> pictures() {
    final folder = Directory('$documents/exercise_pictures');
    return {
      if (folder.existsSync())
        for (final file in folder.listSync().whereType<File>())
          file.uri.pathSegments.last: file.readAsBytesSync(),
    };
  }

  /// The files in the documents folder besides the database and the pictures.
  Set<String> get extraFiles => {
    for (final file in Directory(documents).listSync())
      file.uri.pathSegments.lastWhere((part) => part.isNotEmpty),
  }.difference({'workout_tracker.db', 'exercise_pictures'});

  /// All that is in the database now, whatever tables and columns it has.
  Future<Dump> dump([Database? of]) async {
    final db = of ?? await database;
    final tables = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' "
      "AND name NOT LIKE 'sqlite_%' ORDER BY name",
    );
    return {
      for (final table in [for (final row in tables) '${row['name']}'])
        table: await _dumpTable(db, table),
    };
  }

  Future<List<String>> _dumpTable(Database db, String table) async {
    final info = await db.rawQuery('PRAGMA table_info($table)');
    final columns = [for (final row in info) '${row['name']}'];
    final rows = await db.rawQuery(
      'SELECT rowid AS place, ${columns.join(', ')} FROM $table ORDER BY rowid',
    );
    return [
      for (final row in rows)
        [
          for (final column in ['place', ...columns])
            '$column=${row[column]}<${row[column].runtimeType}>',
        ].join('|'),
    ];
  }

  Future<List<Row>> rows(String table, [String where = '1 = 1']) async =>
      (await database).query(table, where: where, orderBy: 'rowid');
}

/// Every row of [before] is in [after] as it was, but those that [except]
/// allows to go.
void expectUntouched(
  Dump before,
  Dump after, {
  bool Function(String table, String row)? except,
  String? reason,
}) {
  for (final MapEntry(key: table, value: rows) in before.entries) {
    final now = after[table]!.toSet();
    for (final row in rows) {
      if (now.contains(row) || (except?.call(table, row) ?? false)) continue;
      fail('${reason ?? ''} $table lost or changed: $row');
    }
  }
}

final class _Picked extends PlatformFile {
  _Picked(this.path);

  @override
  final String path;

  @override
  Never noSuchMethod(Invocation invocation) => throw UnimplementedError();
}
