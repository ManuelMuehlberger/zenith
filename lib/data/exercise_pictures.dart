import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:logging/logging.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import 'picture_metadata.dart';

/// The pictures of own exercises and of covers. The database keeps only the
/// file name, because an update on iPhone moves the documents folder. Older data
/// can hold an absolute path or a JSON list, those files are read but never
/// deleted.
// policy: allow-public-api used by the exercise store.
class ExercisePictures {
  /// With [documents] it is open already.
  ExercisePictures({String? documents}) : _documents = documents;

  static const folder = 'exercise_pictures';

  /// Is there once the pictures stored by earlier versions are cleaned.
  static const cleanedMark = 'exercise_pictures.cleaned';

  /// Starts the name of a cover picture. Only such files are deleted once
  /// nothing shows them.
  static const coverPrefix = 'cover_';

  /// Holds a picture while it is written over.
  static const _scratch = '.clean';

  final Logger _logger = Logger('ExercisePictures');
  String? _documents;

  Future<void> open() async =>
      _documents = (await getApplicationDocumentsDirectory()).path;

  /// Where the kept pictures lie, null before [open].
  String? get directory => _documents == null ? null : '$_documents/$folder';

  /// The path of the first picture of [image] that is there, else null.
  String? shown(String image) {
    for (final entry in _entries(image)) {
      for (final path in _placesOf(entry)) {
        if (File(path).existsSync()) return path;
      }
    }
    return null;
  }

  List<String> _entries(String image) {
    if (image.trim().isEmpty) return const [];
    try {
      final decoded = jsonDecode(image);
      if (decoded is List) {
        return [
          for (final entry in decoded)
            if ('$entry'.trim().isNotEmpty) '$entry',
        ];
      }
    } on FormatException {
      // A single path or name.
    }
    return [image];
  }

  List<String> _placesOf(String entry) {
    final path = entry.replaceFirst('file://', '');
    if (path.startsWith('/')) return [path];
    final documents = _documents;
    if (documents == null) return const [];
    return ['$documents/$folder/$path', '$documents/$path'];
  }

  /// Copies the picked file, which is only there for a while, and returns the
  /// name to store. What is written about the picture, such as the place,
  /// stays behind. Throws if it cannot be copied.
  Future<String> keep(String picked, {String prefix = ''}) async {
    final directory = Directory('${_documents!}/$folder');
    await directory.create(recursive: true);
    final content = withoutMetadata(await File(picked).readAsBytes());
    final name = '$prefix${const Uuid().v4()}${_endingOf(picked, content)}';
    try {
      await File('${directory.path}/$name').writeAsBytes(content, flush: true);
    } catch (_) {
      // A full disk can leave half a file.
      await _delete(name);
      rethrow;
    }
    return name;
  }

  /// Shrinking a picture can change its format but not its name, so the content
  /// decides. Other content keeps the ending of [path].
  String _endingOf(String path, Uint8List content) {
    final named = path.split('/').last;
    final dot = named.lastIndexOf('.');
    return switch (content) {
      [0xFF, 0xD8, 0xFF, ...] => '.jpg',
      [0x89, 0x50, 0x4E, 0x47, ...] => '.png',
      [0x47, 0x49, 0x46, 0x38, ...] => '.gif',
      _ => dot < 0 ? '' : named.substring(dot).toLowerCase(),
    };
  }

  /// Once: cleans the pictures that earlier versions stored with everything
  /// that was written about them, those of the folder and those that [images]
  /// shows elsewhere in the storage of the app. A picture that cannot be
  /// cleaned is tried at the next start. Never fails.
  Future<void> cleanStored(Iterable<String> images) async {
    final documents = _documents!;
    try {
      final mark = File('$documents/$cleanedMark');
      if (await mark.exists()) return;
      final directory = Directory('$documents/$folder');
      final found = <String>[
        if (await directory.exists())
          await for (final file in directory.list())
            if (file is File) file.path,
        for (final image in images)
          for (final entry in _entries(image))
            for (final path in _placesOf(entry))
              if (await File(path).exists()) path,
      ];
      // The documents folder lies in the private storage of the app.
      final storage = await Directory(documents).parent.resolveSymbolicLinks();
      final paths = <String>{};
      for (final path in found) {
        final real = await File(path).resolveSymbolicLinks();
        // Older data can name a file elsewhere, such as the original in the
        // gallery. That is never written.
        if (real.startsWith('$storage/')) paths.add(real);
      }
      var all = true;
      for (final path in paths) {
        all = await _clean(path) && all;
      }
      if (all) await mark.create();
    } catch (error, stackTrace) {
      _logger.warning('Failed to clean the pictures', error, stackTrace);
    }
  }

  /// Writes a new file and moves it over the old one, so that there is always
  /// a whole picture.
  Future<bool> _clean(String path) async {
    try {
      // What a killed app left of an earlier try.
      if (path.endsWith(_scratch)) {
        await File(path).delete();
        return true;
      }
      final content = await File(path).readAsBytes();
      final clean = withoutMetadata(content);
      if (identical(clean, content)) return true;
      final written = File('$path$_scratch');
      await written.writeAsBytes(clean, flush: true);
      await written.rename(path);
      return true;
    } on FileSystemException catch (error, stackTrace) {
      // Listed before it was removed, such as a scratch file.
      if (!await File(path).exists()) return true;
      _logger.warning('Failed to clean a picture', error, stackTrace);
      return false;
    }
  }

  /// Deletes the cover pictures that are not among [used], if [mayRemove] says
  /// so once there is one. Never fails.
  Future<void> removeUnusedCovers(
    Set<String> used, {
    Future<bool> Function()? mayRemove,
  }) async {
    try {
      final kept = Directory('$_documents/$folder');
      if (!await kept.exists()) return;
      bool? mayStill;
      await for (final file in kept.list()) {
        final name = file.uri.pathSegments.last;
        if (file is File &&
            name.startsWith(coverPrefix) &&
            !used.contains(name)) {
          mayStill ??= await mayRemove?.call() ?? true;
          if (!mayStill) return;
          await _delete(name);
        }
      }
    } catch (error, stackTrace) {
      _logger.warning('Failed to remove old covers', error, stackTrace);
    }
  }

  /// Deletes the files of [dropped] that were kept here and that none of [used]
  /// shows.
  Future<void> remove(
    Iterable<String> dropped, {
    Iterable<String> used = const [],
  }) async {
    // Older data names a file by its whole path.
    final needed = {
      for (final image in used)
        for (final entry in _entries(image)) entry.split('/').last,
    };
    for (final image in dropped) {
      for (final name in _entries(image)) {
        if (!name.contains('/') && !needed.contains(name)) await _delete(name);
      }
    }
  }

  /// A file that stays behind does no harm, so this never fails.
  Future<void> _delete(String name) async {
    final documents = _documents;
    if (documents == null) return;
    try {
      final file = File('$documents/$folder/$name');
      if (await file.exists()) await file.delete();
    } catch (error, stackTrace) {
      _logger.warning('Failed to delete a picture', error, stackTrace);
    }
  }
}
