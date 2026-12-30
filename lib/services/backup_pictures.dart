import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:logging/logging.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../data/exercise_pictures.dart';
import '../data/picture_metadata.dart';

/// The pictures of own exercises and covers inside a backup file. They are in a
/// table that only a backup has, cut into rows that Android can still read. One
/// object serves one backup or one restore.
// policy: allow-public-api the picture part of saving and restoring.
class BackupPictures {
  BackupPictures._(this._pictures, String documents, this._onStep)
    : _folder = '$documents/${ExercisePictures.folder}',
      _staging = _stagingIn(documents);

  static Directory _stagingIn(String documents) =>
      Directory('$documents/${ExercisePictures.folder}.import');

  static const table = 'BackupPicture';

  /// Android cannot read a row of more than about 2 MB.
  static const partSize = 512 * 1024;

  final Logger _logger = Logger('BackupPictures');
  final ExercisePictures _pictures;
  final String _folder;
  final void Function()? _onStep;

  /// Holds the unpacked pictures, and those they replace, until the restore
  /// is over.
  final Directory _staging;

  final _unpacked = <String>[];
  final _added = <String>[];
  final _replaced = <String>[];
  var _keepStaging = false;

  static Future<BackupPictures> open({void Function()? onStep}) async {
    final pictures = ExercisePictures();
    await pictures.open();
    final documents = await getApplicationDocumentsDirectory();
    return BackupPictures._(pictures, documents.path, onStep);
  }

  /// Whether a killed restore left files of pictures in [documents].
  static Future<bool> hasSetAside(String documents) =>
      _stagingIn(documents).exists();

  /// After a killed restore: brings the pictures back that were set aside, over
  /// those of the backup with [replaceExisting], and removes the rest.
  static Future<void> putBack(
    String documents, {
    required bool replaceExisting,
  }) async {
    final staging = _stagingIn(documents);
    if (!await staging.exists()) return;
    final old = Directory('${staging.path}/old');
    if (await old.exists()) {
      await for (final file in old.list()) {
        if (file is! File) continue;
        final target =
            '$documents/${ExercisePictures.folder}/'
            '${file.uri.pathSegments.last}';
        if (replaceExisting || !await File(target).exists()) {
          await file.rename(target);
        }
      }
    }
    await staging.delete(recursive: true);
  }

  /// False if [undo] could not bring every picture back.
  bool get isWhole => !_keepStaging;

  /// Puts the pictures that exercises show, also deleted ones that can be
  /// brought back, into the database at [path], which is a copy and never the
  /// live one. Older data with a path or a list gets
  /// the name of the picture instead, so that it is found on another phone.
  /// Returns how many pictures went in.
  Future<int> pack(String path) async {
    final database = await openDatabase(path, singleInstance: false);
    try {
      // A version of the app without pictures keeps the table of a backup.
      await database.execute('DROP TABLE IF EXISTS $table');
      await database.execute(
        'CREATE TABLE $table (name TEXT NOT NULL, part INTEGER NOT NULL, '
        'data BLOB NOT NULL, PRIMARY KEY (name, part))',
      );
      final exercises = await database.rawQuery(
        'SELECT slug, image FROM Exercise '
        "WHERE isCustom = 1 AND image <> ''",
      );
      final packed = <String>{};
      for (final exercise in exercises) {
        final image = exercise['image']! as String;
        final file = _pictures.shown(image);
        if (file == null) continue;
        final name = _nameOf(file);
        if (!packed.contains(name)) {
          if (!await _packFile(database, name, file)) continue;
          packed.add(name);
        }
        if (name != image) {
          await database.update(
            'Exercise',
            {'image': name},
            where: 'slug = ?',
            whereArgs: [exercise['slug']],
          );
        }
      }
      for (final name in await _coversIn(database)) {
        final file = _pictures.shown(name);
        if (file == null || packed.contains(name)) continue;
        if (await _packFile(database, name, file)) packed.add(name);
      }
      return packed.length;
    } finally {
      await database.close();
    }
  }

  /// The name in the pictures folder. A file from elsewhere gets one that is
  /// the same in every backup.
  String _nameOf(String path) {
    final file = path.split('/').last;
    if (path == '$_folder/$file' && _isName(file)) return file;
    final dot = file.lastIndexOf('.');
    final ending = dot < 0 ? '' : file.substring(dot).toLowerCase();
    return '${const Uuid().v5(Namespace.url.value, path)}$ending';
  }

  /// False if the file cannot be read, which leaves nothing of it behind.
  /// A picture of earlier versions goes in without what is written about it.
  Future<bool> _packFile(Database database, String name, String path) async {
    final Uint8List content;
    try {
      content = withoutMetadata(await File(path).readAsBytes());
    } on FileSystemException catch (error, stackTrace) {
      _logger.warning('Left a picture out', error, stackTrace);
      return false;
    }
    await database.transaction((transaction) async {
      var part = 0;
      var at = 0;
      Uint8List data;
      do {
        final end = min(at + partSize, content.length);
        data = Uint8List.sublistView(content, at, end);
        await transaction.insert(table, {
          'name': name,
          'part': part++,
          'data': data,
        });
        at = end;
      } while (data.length == partSize);
    });
    return true;
  }

  /// Takes the pictures out of the database at [path], a copy of a backup, and
  /// removes their table. The pictures folder is not touched yet.
  Future<void> unpack(String path) async {
    final database = await openDatabase(path, singleInstance: false);
    try {
      final tables = await database.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table' AND name = ?",
        [table],
      );
      if (tables.isEmpty) return;
      if (await _staging.exists()) await _staging.delete(recursive: true);
      await Directory('${_staging.path}/new').create(recursive: true);
      await Directory('${_staging.path}/old').create();
      // Names come from the file. Only those of exercises are taken.
      final used = {
        for (final row in await database.rawQuery('SELECT image FROM Exercise'))
          row['image'],
        ...await _coversIn(database),
      };
      final names = await database.rawQuery('SELECT DISTINCT name FROM $table');
      for (final row in names) {
        final name = row['name'];
        if (name is! String || !_isName(name) || !used.contains(name)) {
          _logger.warning('Skipped a picture of the backup');
          continue;
        }
        await _unpackFile(database, name);
        _unpacked.add(name);
      }
      await database.execute('DROP TABLE $table');
      // Gives the space back, or the live database stays that large.
      await database.execute('VACUUM');
    } finally {
      await database.close();
    }
  }

  Future<void> _unpackFile(Database database, String name) async {
    final file = await File(
      '${_staging.path}/new/$name',
    ).open(mode: FileMode.write);
    try {
      for (var part = 0; ; part++) {
        final rows = await database.query(
          table,
          columns: ['data'],
          where: 'name = ? AND part = ?',
          whereArgs: [name, part],
        );
        if (rows.isEmpty) break;
        await file.writeFrom(rows.single['data']! as Uint8List);
      }
    } finally {
      await file.close();
    }
    final unpacked = File('${_staging.path}/new/$name');
    final content = await unpacked.readAsBytes();
    final clean = withoutMetadata(content);
    if (!identical(clean, content)) await unpacked.writeAsBytes(clean);
  }

  static bool _isName(String name) =>
      name.isNotEmpty &&
      name != '.' &&
      name != '..' &&
      !name.contains(RegExp(r'[/\\\x00]'));

  /// Moves the unpacked pictures into the pictures folder. A file of the same
  /// name is put aside, so that [undo] can bring it back.
  Future<void> place() async {
    if (_unpacked.isEmpty) return;
    await Directory(_folder).create(recursive: true);
    for (final name in _unpacked) {
      final target = '$_folder/$name';
      if (await File(target).exists()) {
        // Moved, not copied: what is set aside is always a whole picture.
        await File(target).rename('${_staging.path}/old/$name');
        _replaced.add(name);
        _onStep?.call();
      } else {
        _added.add(name);
      }
      await File('${_staging.path}/new/$name').rename(target);
      _onStep?.call();
    }
  }

  /// Leaves the pictures folder as it was before [place]. Never throws, the
  /// error that led here counts.
  Future<void> undo() async {
    for (final name in _added) {
      try {
        final file = File('$_folder/$name');
        if (await file.exists()) await file.delete();
      } catch (error, stackTrace) {
        _logger.warning('Failed to remove a picture', error, stackTrace);
      }
    }
    for (final name in _replaced) {
      try {
        await File('${_staging.path}/old/$name').rename('$_folder/$name');
      } catch (error, stackTrace) {
        // The only copy left is the one put aside.
        _keepStaging = true;
        _logger.severe('Failed to bring a picture back', error, stackTrace);
      }
    }
  }

  /// Removes what is left of a restore. Never throws.
  Future<void> discard() async {
    if (_keepStaging) return;
    try {
      if (await _staging.exists()) await _staging.delete(recursive: true);
    } catch (error, stackTrace) {
      _logger.warning('Failed to tidy up', error, stackTrace);
    }
  }

  static final _draftCover = RegExp('"coverImage":"([^"]+)"');

  /// The cover pictures of workouts, past workouts and unsaved changes.
  /// Older data has none.
  static Future<List<String>> _coversIn(DatabaseExecutor database) async {
    final names = <String>[];
    for (final table in ['WorkoutTemplate', 'Workout']) {
      final columns = await database.rawQuery('PRAGMA table_info($table)');
      if (!columns.any((column) => column['name'] == 'coverImage')) continue;
      final rows = await database.rawQuery(
        'SELECT coverImage FROM $table WHERE coverImage IS NOT NULL',
      );
      names.addAll([for (final row in rows) row['coverImage']! as String]);
    }
    final drafts = await database.rawQuery(
      "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = 'PlanDraft'",
    );
    if (drafts.isNotEmpty) {
      for (final row in await database.query('PlanDraft')) {
        final found = _draftCover.firstMatch(row['content']! as String);
        if (found != null) names.add(found[1]!);
      }
    }
    return names;
  }

  /// The pictures named by the database at [path], or null if it cannot be
  /// read. It is only read.
  Future<List<String>?> imagesIn(String path) async {
    Database? database;
    try {
      database = await openDatabase(
        path,
        readOnly: true,
        singleInstance: false,
      );
      final rows = await database.rawQuery(
        "SELECT image FROM Exercise WHERE image <> ''",
      );
      return [
        for (final row in rows) row['image']! as String,
        ...await _coversIn(database),
      ];
    } catch (error, stackTrace) {
      _logger.warning('Could not read the pictures', error, stackTrace);
      return null;
    } finally {
      await database?.close();
    }
  }

  /// After a restore: deletes the pictures of the replaced data that the new
  /// data at [path] does not show. If either side is unknown, all files stay.
  Future<void> removeReplaced(List<String>? replaced, String path) async {
    if (replaced == null) return;
    final used = await imagesIn(path);
    if (used != null) await _pictures.remove(replaced, used: used);
  }
}
