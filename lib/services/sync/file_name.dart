import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'book_lock.dart';
import 'place.dart';
import 'stamp.dart';

// policy: allow-public-api what a file in a place is.
enum FileKind {
  /// The whole book of a phone. All phones read it.
  state,

  /// What a phone had before it joined. No phone reads it by itself, and it is
  /// never deleted.
  before,
}

/// The name of a file that holds the whole book of a phone. Nobody else can
/// have it, so no file is ever written twice. The names of one writer sort by
/// their age.
// policy: allow-public-api how the files in a place are named.
final class StateName {
  StateName._(this.text, this.kind, this.book, this.writer, this.time);

  /// Null for the name of any other file.
  static StateName? parse(String text, {FileKind kind = FileKind.state}) {
    final words = text.split('.');
    if (words case [
      final first,
      final book,
      final writer,
      final time,
      _,
      'zen',
    ] when first == kind.name && _form.hasMatch(text)) {
      return StateName._(text, kind, book, writer, time);
    }
    return null;
  }

  // policy: allow-public-api the only way to a new name.
  static StateName of({
    required String book,
    required String stamp,
    required String random,
    FileKind kind = FileKind.state,
  }) {
    final writer = Stamp.writerOf(stamp);
    final time = Stamp.timeOf(stamp);
    return StateName.parse(
      '${kind.name}.$book.$writer.$time.$random.zen',
      kind: kind,
    )!;
  }

  static final _form = RegExp(
    r'^[a-z]+\.[0-9a-z]{16}\.[0-9a-z]{16}\.'
    r'[0-9a-z]{9}-[0-9a-z]{4}\.[0-9a-z]{16}\.zen$',
  );

  final String text;
  final FileKind kind;
  final String book;
  final String writer;

  /// Sorts by age, as far as the clocks of the phones are right.
  final String time;

  /// By the clock of its phone, in the time zone of this one.
  DateTime get savedAt => Stamp.dateOf(time).toLocal();
}

/// The name of a file that holds one picture. Which one is only known to who has
/// the key, if there is a password. A picture never changes under its name in
/// the app, so all files with one [picture] hold the same.
// policy: allow-public-api how the files in a place are named.
final class PictureName {
  PictureName._(this.text, this.book, this.picture);

  /// Null for the name of any other file.
  static PictureName? parse(String text) {
    if (!_form.hasMatch(text)) return null;
    final [_, book, picture, ...] = text.split('.');
    return PictureName._(text, book, picture);
  }

  static PictureName of({
    required String book,
    required String picture,
    required String random,
  }) => parse('picture.$book.$picture.$random.zen')!;

  /// What stands for the picture [name] in a file name.
  static String keyOf(String name, {required String book, BookSeal? seal}) =>
      (seal?.nameOf(name) ?? '${sha256.convert(utf8.encode('$book $name'))}')
          .substring(0, 32);

  static final _form = RegExp(
    r'^picture\.[0-9a-z]{16}\.[0-9a-f]{32}\.[0-9a-z]{16}\.zen$',
  );

  final String text;
  final String book;
  final String picture;
}

/// The files of [book] in a place: the last one of every phone, and then the
/// others, each time from the newest on.
// policy: allow-public-api the order in which a new phone reads.
List<StateName> newestFirst(List<PlaceFile> listed, String book) {
  final names = {
    for (final (:name, size: _) in listed)
      if (StateName.parse(name) case final parsed? when parsed.book == book)
        name: parsed,
  }.values.toList()..sort((a, b) => b.time.compareTo(a.time));
  final writers = <String>{};
  final last = [
    for (final name in names)
      if (writers.add(name.writer)) name,
  ];
  return {...last, ...names}.toList();
}
