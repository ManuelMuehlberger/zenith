import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'book_lock.dart';

/// The file is damaged, or not one of ours.
// policy: allow-public-api it is skipped, never joined and never deleted.
final class BadFile implements Exception {
  const BadFile(this.reason);
  final String reason;
  @override
  String toString() => 'BadFile: $reason';
}

/// Only a newer version of the app can join the file without a mistake.
// policy: allow-public-api the page asks for an update.
final class TooNewFile implements Exception {
  const TooNewFile();
}

/// What is the same in every file: a line that says what it is, a line with the
/// checksum, and the content. With a password the content is locked, and the
/// first line has the lock. The checksum then only tells a damaged file from a
/// wrong key; that nobody changed it is known by opening it.
// policy: allow-public-api the format of the sync.
abstract final class Envelope {
  /// What this version writes. A version that adds something keeps it, and one
  /// that changes the meaning of something raises it.
  static const format = 1;

  static const _newLine = 10;

  static Uint8List close(
    String name,
    Uint8List content, {
    required String kind,
    required String book,
    BookSeal? seal,
    int needs = format,
  }) {
    final head = utf8.encode(
      jsonEncode({
        'zenith': kind,
        'format': format,
        'needs': needs,
        'book': book,
        'lock': ?seal?.lock.toJson(),
      }),
    );
    final body = seal?.close(content, _bound(name, head)) ?? content;
    return (BytesBuilder(copy: false)
          ..add(head)
          ..addByte(_newLine)
          ..add(utf8.encode(_sum(name, head, body)))
          ..addByte(_newLine)
          ..add(body))
        .takeBytes();
  }

  /// Binds the name and the head to the content, so that neither can change.
  static Uint8List _bound(String name, List<int> head) =>
      Uint8List.fromList([...utf8.encode(name), _newLine, ...head, _newLine]);

  static String _sum(String name, List<int> head, List<int> body) =>
      sha256.convert([..._bound(name, head), ...body]).toString();

  /// Throws [BadFile] or [TooNewFile]. With a [seal] only a locked file is
  /// opened, and without one only an open file, whoever may have put the other
  /// kind there.
  static ({String book, BookLock? lock, Uint8List content}) open(
    String name,
    Uint8List bytes, {
    required String kind,
    required int mostBytes,
    BookSeal? seal,
  }) => guard(() {
    final (:head, :headBytes, :body) = _split(name, bytes, kind, mostBytes);
    final lock = _lockOf(head);
    if (lock != null && seal == null) throw const BadFile('locked');
    if (lock == null && seal != null) throw const BadFile('not locked');
    final content = seal == null
        ? body
        : seal.open(body, _bound(name, headBytes));
    if (content == null) throw const BadFile('another key');
    return (book: head['book']! as String, lock: lock, content: content);
  });

  /// The lock in the head of a file, which needs no key, or null if the file is
  /// open. Throws like [open].
  static BookLock? lockIn(
    String name,
    Uint8List bytes, {
    required String kind,
    required int mostBytes,
  }) => guard(() => _lockOf(_split(name, bytes, kind, mostBytes).head));

  static BookLock? _lockOf(Map<Object?, Object?> head) =>
      head.containsKey('lock') ? BookLock.parse(head['lock']) : null;

  /// Everything that is wrong with the bytes is a [BadFile].
  static T guard<T>(T Function() read) {
    try {
      return read();
    } on FormatException catch (error) {
      // Not the text around the error, it could hold something personal.
      throw BadFile(error.message);
    } on RangeError {
      throw const BadFile('stamp');
    } on StateError {
      throw const BadFile('empty');
    } on TypeError {
      throw const BadFile('types');
    }
  }

  static ({Map<Object?, Object?> head, Uint8List headBytes, Uint8List body})
  _split(String name, Uint8List bytes, String kind, int mostBytes) {
    if (bytes.length > mostBytes) throw const BadFile('too large');
    final headEnd = bytes.indexOf(_newLine);
    final sumEnd = headEnd + 65;
    if (headEnd < 0 || bytes.length <= sumEnd || bytes[sumEnd] != _newLine) {
      throw const BadFile('no head');
    }
    final headBytes = Uint8List.sublistView(bytes, 0, headEnd);
    final head = jsonDecode(utf8.decode(headBytes));
    if (head is! Map || head['zenith'] != kind || head['needs'] is! int) {
      throw BadFile('not a $kind');
    }
    final body = Uint8List.sublistView(bytes, sumEnd + 1);
    final sum = ascii.decode(bytes.sublist(headEnd + 1, sumEnd));
    if (sum != _sum(name, headBytes, body)) throw const BadFile('checksum');
    if (head['needs'] as int > format) throw const TooNewFile();
    return (head: head, headBytes: headBytes, body: body);
  }
}
