import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:logging/logging.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../../data/exercise_pictures.dart';
import '../../data/picture_metadata.dart';
import 'book_lock.dart';
import 'envelope.dart';
import 'file_name.dart';
import 'place.dart';
import 'sync_engine.dart';
import 'sync_schema.dart';
import 'sync_store.dart';

/// Files by name with the sizes the place says. A place can list one twice.
// policy: allow-public-api what a run knows of the place.
typedef Listed = Map<String, Set<int?>>;

/// How the pictures went. Those [missing] are shown somewhere and are neither on
/// this phone nor whole in the place. A [problem] of the place stopped it, and
/// the next run goes on.
// policy: allow-public-api what the page says about the pictures.
typedef PicturesDone = ({
  int arrived,
  int missing,
  int tooLarge,
  PlaceProblem? problem,
});

// policy: allow-public-api the report of a run that had none.
const PicturesDone noPictures = (
  arrived: 0,
  missing: 0,
  tooLarge: 0,
  problem: null,
);

/// The pictures of covers and own exercises. In the app a picture has a name
/// that nobody else can have, and is never changed under it. So there is nothing
/// to decide: what the rows of this phone show is sent if the place lacks it and
/// fetched if the phone does. Nothing is ever deleted, neither here nor there.
// policy: allow-public-api the part of a run that is about pictures.
final class SyncPictures {
  SyncPictures(this._place, this._around, this._step);

  final Place _place;
  final SyncSurroundings _around;

  /// Called between all calls to the place. It can end the run.
  final Future<void> Function() _step;

  final _logger = Logger('SyncPictures');

  /// The app shrinks what a person picks to far less.
  // policy: allow-public-api what a phone can hold in its memory.
  static const mostBytes = 20 * 1024 * 1024;
  static const _mostFileBytes = mostBytes + 64 * 1024;
  static const _kind = 'picture';

  /// One that can be a file in the folder. Names come from other phones, and
  /// none of them may lead out of it.
  // policy: allow-public-api what is done with the name of another phone.
  static bool isName(String name) =>
      name.isNotEmpty &&
      name.length <= 200 &&
      name != '.' &&
      name != '..' &&
      !name.contains(RegExp(r'[/\\\x00-\x1F]'));

  static Uint8List encode(
    String name,
    Uint8List picture, {
    required String book,
    BookSeal? seal,
  }) => Envelope.close(name, picture, kind: _kind, book: book, seal: seal);

  static Uint8List decode(String name, Uint8List bytes, {BookSeal? seal}) {
    final (:book, lock: _, :content) = Envelope.open(
      name,
      bytes,
      kind: _kind,
      mostBytes: _mostFileBytes,
      seal: seal,
    );
    if (book != PictureName.parse(name)?.book) {
      throw const BadFile('another book');
    }
    if (content.isEmpty) throw const BadFile('empty');
    return content;
  }

  /// Earlier versions kept a picture anywhere and stored where. That says
  /// nothing on another phone, so such a picture is copied to the others and its
  /// row gets the name.
  Future<void> adopt() async {
    final pictures = await _around.pictures?.call();
    if (pictures == null) return;
    final db = await _around.database();
    final rows = await db.query(
      exerciseTable.table,
      columns: ['slug', 'image'],
      where: "isCustom = 1 AND image <> ''",
    );
    for (final row in rows) {
      final image = row['image']! as String;
      final path = pictures.shown(image);
      if (path == null || path == '${pictures.directory}/$image') continue;
      final file = path.split('/').last;
      final dot = file.lastIndexOf('.');
      final ending = dot < 0 ? '' : file.substring(dot).toLowerCase();
      // The same one for the same picture, however often this is done.
      final name = '${const Uuid().v5(Namespace.url.value, path)}$ending';
      final isThere = await _write(pictures, name, await _read(path));
      if (!isThere) continue;
      await db.update(
        exerciseTable.table,
        {'image': name},
        where: 'slug = ? AND image = ?',
        whereArgs: [row['slug'], image],
      );
    }
  }

  /// Everything that a person can see on this phone, now or after bringing an
  /// exercise back.
  // policy: allow-public-api those of an earlier day are fetched before it.
  static Future<Set<String>> shownIn(DatabaseExecutor db) async => {
    for (final sql in [
      'SELECT image AS name FROM Exercise WHERE isCustom = 1',
      'SELECT coverImage AS name FROM WorkoutTemplate',
      'SELECT coverImage AS name FROM Workout WHERE status = $finishedStatus',
    ])
      for (final row in await db.rawQuery(sql))
        if (row['name'] case final String name when isName(name)) name,
  };

  /// Sends and fetches what is missing. With [only] just those pictures are
  /// fetched, for rows that are not on this phone yet, and none is sent.
  Future<PicturesDone> sync(
    Listed listed, {
    required String book,
    required BookSeal? seal,
    Set<String>? only,
  }) async {
    final pictures = await _around.pictures?.call();
    if (pictures == null) return noPictures;
    final db = await _around.database();
    final run = _Run(
      this,
      pictures,
      db,
      listed,
      files: await SyncStore.readFiles(db),
      book: book,
      seal: seal,
    );
    PlaceProblem? problem;
    try {
      final names = only?.where(isName) ?? await shownIn(db);
      for (final name in names.toList()..sort()) {
        await run.look(name, maySend: only == null);
      }
    } on PlaceError catch (error) {
      problem = error.problem;
    }
    return (
      arrived: run.arrived,
      missing: run.missing,
      tooLarge: run.tooLarge,
      problem: problem,
    );
  }

  /// Null if it is not there, or cannot be read.
  Future<Uint8List?> _read(String path) async {
    try {
      final file = File(path);
      if (!await file.exists()) return null;
      return withoutMetadata(await file.readAsBytes());
    } on FileSystemException catch (error, stackTrace) {
      _logger.warning('Could not read a picture', error, stackTrace);
      return null;
    }
  }

  /// Never over a picture that is there. Returns whether there is one now.
  Future<bool> _write(
    ExercisePictures pictures,
    String name,
    Uint8List? content,
  ) async {
    final file = File('${pictures.directory}/$name');
    if (await _isThere(file)) return true;
    if (content == null || content.isEmpty) return false;
    final part = File('${file.path}.part');
    try {
      await file.parent.create(recursive: true);
      await part.writeAsBytes(content, flush: true);
      await part.rename(file.path);
      return true;
    } on FileSystemException catch (error, stackTrace) {
      _logger.warning('Could not keep a picture', error, stackTrace);
      return false;
    }
  }

  /// An empty file is what a full disk leaves.
  static Future<bool> _isThere(File file) async =>
      await file.exists() && await file.length() > 0;
}

/// The pictures of one run.
final class _Run {
  _Run(
    this._all,
    this._pictures,
    this._db,
    Listed listed, {
    required Map<String, SyncFile> files,
    required String book,
    required BookSeal? seal,
  }) : _files = files,
       _book = book,
       _seal = seal {
    for (final MapEntry(:key, :value) in listed.entries) {
      final name = PictureName.parse(key);
      if (name?.book != _book) continue;
      (_copies[name!.picture] ??= {})[key] = value;
    }
  }

  final SyncPictures _all;
  final ExercisePictures _pictures;
  final Database _db;
  final Map<String, SyncFile> _files;
  final String _book;
  final BookSeal? _seal;

  /// The files of each picture. Two phones can send the same one at once.
  final _copies = <String, Listed>{};

  var arrived = 0;
  var missing = 0;
  var tooLarge = 0;

  /// Sends or fetches the picture [name], if either side lacks it.
  Future<void> look(String name, {required bool maySend}) async {
    final key = PictureName.keyOf(name, book: _book, seal: _seal);
    final copies = _copies[key] ?? const {};
    final local = File('${_pictures.directory}/$name');
    if (await SyncPictures._isThere(local)) {
      if (!maySend) return;
      if (copies.entries.any(_isWhole)) return;
      // One that this phone has not looked at yet may be fine.
      if (await _read(copies) == null) await _send(key, local);
      return;
    }
    final content = await _read(copies);
    if (content != null && await _all._write(_pictures, name, content)) {
      arrived++;
    } else {
      missing++;
    }
  }

  bool _isWhole(MapEntry<String, Set<int?>> copy) {
    final file = _files[copy.key];
    return file?.size != null &&
        (file!.state == FileState.mine || file.state == FileState.seen) &&
        (copy.value.contains(null) || copy.value.contains(file.size));
  }

  /// The first whole one of [copies], or null.
  Future<Uint8List?> _read(Listed copies) async {
    for (final MapEntry(key: name, value: sizes) in copies.entries) {
      final known = _files[name];
      if (known?.state == FileState.tooNew ||
          known?.state == FileState.broken && sizes.contains(known!.size)) {
        continue;
      }
      final Uint8List bytes;
      try {
        // It would fill up the phone.
        if (sizes.any((size) => (size ?? 0) > SyncPictures._mostFileBytes)) {
          continue;
        }
        bytes = await _all._place.read(name);
      } on PlaceError catch (error) {
        if (error.problem != PlaceProblem.gone) rethrow;
        continue;
      }
      await _all._step();
      var state = known?.state == FileState.mine
          ? FileState.mine
          : FileState.seen;
      Uint8List? content;
      try {
        content = SyncPictures.decode(name, bytes, seal: _seal);
      } on BadFile {
        // An answer can also be cut off.
        if (!sizes.contains(bytes.length) && !sizes.contains(null)) continue;
        if (state == FileState.mine && sizes.contains(bytes.length)) {
          // Of a run that was cut off. Nobody else can do anything with it.
          await _all._place.delete(name);
          state = FileState.deleted;
        } else {
          state = FileState.broken;
        }
      } on TooNewFile {
        state = FileState.tooNew;
      }
      await _note(SyncFile(name, state, size: bytes.length));
      if (content != null) return content;
    }
    return null;
  }

  Future<void> _send(String key, File local) async {
    final picture = await _all._read(local.path);
    if (picture == null || picture.isEmpty) return;
    if (picture.length > SyncPictures.mostBytes) {
      tooLarge++;
      return;
    }
    final name = PictureName.of(
      book: _book,
      picture: key,
      random: _all._around.newId(),
    ).text;
    final bytes = SyncPictures.encode(name, picture, book: _book, seal: _seal);
    await _note(SyncFile(name, FileState.mine));
    await _all._place.write(name, bytes);
    await _all._step();
    // A place can say that it stored a file and not have done it.
    if (!listEquals(await _all._place.read(name), bytes)) {
      throw const PlaceError(PlaceProblem.strange);
    }
    await _all._step();
    await _note(SyncFile(name, FileState.mine, size: bytes.length));
  }

  Future<void> _note(SyncFile file) async {
    await SyncStore.writeFile(_db, file);
    _files[file.name] = file;
    await _all._step();
  }
}
