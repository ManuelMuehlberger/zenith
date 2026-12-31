import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'book_lock.dart';
import 'canonical.dart';
import 'part.dart';
import 'part_values.dart';
import 'stamp.dart';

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

/// What a state file holds: the whole book of one phone, and who wrote it.
// policy: allow-public-api the content of a state file.
final class PhoneState {
  const PhoneState({
    required this.book,
    required this.writer,
    required this.phone,
    required this.app,
    required this.saved,
    required this.parts,
    this.skipped = 0,
    this.lock,
  });

  final String book;
  final String writer;

  /// Its name, for the person.
  final String phone;
  final String app;

  /// By the clock of the phone, in UTC.
  final DateTime saved;
  final Book parts;

  /// Parts that the app could not have read. They are left out.
  final int skipped;

  /// The one in the head, if there is a password.
  final BookLock? lock;
}

/// Writes and reads state files: a line that says what it is, a line with the
/// checksum, and packed lines of JSON, one for each part. With a password, these
/// are locked, and the first line has the lock. The checksum then only tells a
/// damaged file from a wrong key; that nobody changed it is known by opening it.
// policy: allow-public-api the format of the sync.
abstract final class StateFile {
  /// What this version writes. A version that adds something keeps it, and one
  /// that changes the meaning of something raises it.
  static const format = 1;

  // policy: allow-public-api what a phone can hold in its memory.
  static const mostBytes = 64 * 1024 * 1024;
  static const _mostUnpacked = 4 * mostBytes;

  static Uint8List encode(
    String name,
    PhoneState state, {
    BookSeal? seal,
    int needs = format,
  }) {
    final head = utf8.encode(
      jsonEncode({
        'zenith': 'state',
        'format': format,
        'needs': needs,
        'book': state.book,
        'lock': ?seal?.lock.toJson(),
      }),
    );
    var body = Uint8List.fromList(gzip.encode(utf8.encode(_lines(state))));
    if (seal != null) body = seal.close(body, _bound(name, head));
    return (BytesBuilder(copy: false)
          ..add(head)
          ..addByte(_newLine)
          ..add(utf8.encode(_sum(name, head, body)))
          ..addByte(_newLine)
          ..add(body))
        .takeBytes();
  }

  static const _newLine = 10;

  /// Binds the name and the head to the content, so that neither can change.
  static Uint8List _bound(String name, List<int> head) =>
      Uint8List.fromList([...utf8.encode(name), _newLine, ...head, _newLine]);

  static String _sum(String name, List<int> head, List<int> body) =>
      sha256.convert([..._bound(name, head), ...body]).toString();

  static String _lines(PhoneState state) {
    final stamps = {for (final part in state.parts.values) part.stamp}.toList()
      ..sort();
    final places = {for (final (index, stamp) in stamps.indexed) stamp: index};
    final text = StringBuffer(
      jsonEncode({
        'book': state.book,
        'writer': state.writer,
        'phone': state.phone,
        'app': state.app,
        'saved': state.saved.toUtc().toIso8601String(),
        'parts': state.parts.length,
        'stamps': stamps,
      }),
    );
    for (final key in state.parts.keys.toList()..sort()) {
      final part = state.parts[key]!;
      // The value is JSON already.
      text.write('\n[${jsonEncode(key)},${places[part.stamp]},${part.value}');
      if (part.over case final over?) text.write(',${jsonEncode(over)}');
      text.write(']');
    }
    return text.toString();
  }

  /// Throws [BadFile] or [TooNewFile]. With a [seal] only a locked file is
  /// read, and without one only an open file, whoever may have put the other
  /// kind there.
  static PhoneState decode(String name, Uint8List bytes, {BookSeal? seal}) =>
      _guard(() {
        final (:head, :headBytes, :body) = _split(name, bytes);
        final lock = _lockOf(head);
        if (lock != null && seal == null) throw const BadFile('locked');
        if (lock == null && seal != null) throw const BadFile('not locked');
        final packed = seal == null
            ? body
            : seal.open(body, _bound(name, headBytes));
        if (packed == null) throw const BadFile('another key');
        final state = _read(_unpack(packed), lock);
        if (state.book != head['book']) throw const BadFile('another book');
        return state;
      });

  /// The lock in the head of a file, which needs no key. Throws [BadFile], also
  /// if there is none, or [TooNewFile].
  static BookLock readLock(String name, Uint8List bytes) => _guard(
    () =>
        _lockOf(_split(name, bytes).head) ??
        (throw const BadFile('not locked')),
  );

  /// Whether a password is needed. Throws like [readLock].
  static bool isLocked(String name, Uint8List bytes) =>
      _guard(() => _lockOf(_split(name, bytes).head) != null);

  static BookLock? _lockOf(Map<Object?, Object?> head) =>
      head.containsKey('lock') ? BookLock.parse(head['lock']) : null;

  /// Everything that is wrong with the bytes is a [BadFile].
  static T _guard<T>(T Function() read) {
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
  _split(String name, Uint8List bytes) {
    if (bytes.length > mostBytes) throw const BadFile('too large');
    final headEnd = bytes.indexOf(_newLine);
    final sumEnd = headEnd + 65;
    if (headEnd < 0 || bytes.length <= sumEnd || bytes[sumEnd] != _newLine) {
      throw const BadFile('no head');
    }
    final headBytes = Uint8List.sublistView(bytes, 0, headEnd);
    final head = jsonDecode(utf8.decode(headBytes));
    if (head is! Map || head['zenith'] != 'state' || head['needs'] is! int) {
      throw const BadFile('not a state');
    }
    final body = Uint8List.sublistView(bytes, sumEnd + 1);
    final sum = ascii.decode(bytes.sublist(headEnd + 1, sumEnd));
    if (sum != _sum(name, headBytes, body)) throw const BadFile('checksum');
    if (head['needs'] as int > format) throw const TooNewFile();
    return (head: head, headBytes: headBytes, body: body);
  }

  static String _unpack(Uint8List body) {
    final parts = BytesBuilder(copy: false);
    gzip.decoder.startChunkedConversion(_Limited(parts, _mostUnpacked))
      ..add(body)
      ..close();
    return utf8.decode(parts.takeBytes());
  }

  static PhoneState _read(String text, BookLock? lock) {
    final lines = const LineSplitter().convert(text);
    final about = jsonDecode(lines.first) as Map<String, Object?>;
    final stamps = (about['stamps']! as List).cast<String>();
    if (!stamps.every(Stamp.isValid) || about['parts'] != lines.length - 1) {
      throw const BadFile('head');
    }
    final parts = <String, Part>{};
    var skipped = 0;
    for (final line in lines.skip(1)) {
      final [key as String, stamp as int, value, ...rest] =
          jsonDecode(line) as List<Object?>;
      final over = rest.firstOrNull as String?;
      if (parts.containsKey(key) || over != null && !Stamp.isValid(over)) {
        throw const BadFile('part');
      }
      final part = Part(
        stamps[stamp],
        value == null ? null : canonical(value),
        over: over,
      );
      try {
        checkPart(key, value);
      } on FormatException {
        skipped++;
        continue;
      }
      parts[key] = part;
    }
    return PhoneState(
      book: about['book']! as String,
      writer: about['writer']! as String,
      phone: about['phone']! as String,
      app: about['app']! as String,
      saved: DateTime.parse(about['saved']! as String),
      parts: parts,
      skipped: skipped,
      lock: lock,
    );
  }
}

/// A small file can unpack to more than a phone has.
final class _Limited implements Sink<List<int>> {
  _Limited(this._parts, this._most);

  final BytesBuilder _parts;
  final int _most;

  @override
  void add(List<int> data) {
    if (_parts.length + data.length > _most) throw const BadFile('unpacked');
    _parts.add(data);
  }

  @override
  void close() {}
}
