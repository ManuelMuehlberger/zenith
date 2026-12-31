import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'book_lock.dart';
import 'canonical.dart';
import 'envelope.dart';
import 'part.dart';
import 'part_values.dart';
import 'stamp.dart';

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

/// Writes and reads state files. Their content is packed lines of JSON, one for
/// each part, see [Envelope] for what is around it.
// policy: allow-public-api the format of the sync.
abstract final class StateFile {
  // policy: allow-public-api what this version writes.
  static const format = Envelope.format;

  // policy: allow-public-api what a phone can hold in its memory.
  static const mostBytes = 64 * 1024 * 1024;
  static const _mostUnpacked = 4 * mostBytes;
  static const _kind = 'state';

  static Uint8List encode(
    String name,
    PhoneState state, {
    BookSeal? seal,
    int needs = format,
  }) => Envelope.close(
    name,
    Uint8List.fromList(gzip.encode(utf8.encode(_lines(state)))),
    kind: _kind,
    book: state.book,
    seal: seal,
    needs: needs,
  );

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

  /// Throws like [Envelope.open].
  static PhoneState decode(String name, Uint8List bytes, {BookSeal? seal}) {
    final (:book, :lock, :content) = Envelope.open(
      name,
      bytes,
      kind: _kind,
      mostBytes: mostBytes,
      seal: seal,
    );
    final state = Envelope.guard(() => _read(_unpack(content), lock));
    if (state.book != book) throw const BadFile('another book');
    return state;
  }

  /// Like [Envelope.lockIn], and a file without one is a [BadFile] too.
  static BookLock readLock(String name, Uint8List bytes) =>
      _lockIn(name, bytes) ?? (throw const BadFile('not locked'));

  /// Whether a password is needed. Throws like [readLock].
  static bool isLocked(String name, Uint8List bytes) =>
      _lockIn(name, bytes) != null;

  static BookLock? _lockIn(String name, Uint8List bytes) =>
      Envelope.lockIn(name, bytes, kind: _kind, mostBytes: mostBytes);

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
