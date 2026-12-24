import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:logging/logging.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

/// The pictures of own exercises. The database keeps only the file name,
/// because an update on iPhone moves the documents folder. Older data can hold
/// an absolute path or a JSON list, those files are read but never deleted.
// policy: allow-public-api used by the exercise store.
class ExercisePictures {
  static const folder = 'exercise_pictures';

  final Logger _logger = Logger('ExercisePictures');
  String? _documents;

  Future<void> open() async =>
      _documents = (await getApplicationDocumentsDirectory()).path;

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
  /// name to store. Throws if it cannot be copied.
  Future<String> keep(String picked) async {
    final directory = Directory('${_documents!}/$folder');
    await directory.create(recursive: true);
    final name = '${const Uuid().v4()}${await _endingOf(picked)}';
    try {
      await File(picked).copy('${directory.path}/$name');
    } catch (_) {
      // A full disk can leave half a file.
      await _delete(name);
      rethrow;
    }
    return name;
  }

  /// Shrinking a picture can change its format but not its name, so the content
  /// decides. Other content keeps the ending of [path].
  Future<String> _endingOf(String path) async {
    final file = await File(path).open();
    final Uint8List head;
    try {
      head = await file.read(4);
    } finally {
      await file.close();
    }
    final named = path.split('/').last;
    final dot = named.lastIndexOf('.');
    return switch (head) {
      [0xFF, 0xD8, 0xFF, _] => '.jpg',
      [0x89, 0x50, 0x4E, 0x47] => '.png',
      [0x47, 0x49, 0x46, 0x38] => '.gif',
      _ => dot < 0 ? '' : named.substring(dot).toLowerCase(),
    };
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
