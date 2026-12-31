import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/sync/file_name.dart';
import 'package:zenith/services/sync/stamp.dart';

void main() {
  final book = 'b' * 16;
  final writer = 'w' * 16;
  StateName named(int time, {String random = '1111111111111111'}) =>
      StateName.of(
        book: book,
        stamp: Stamp.next(
          now: DateTime.fromMillisecondsSinceEpoch(time),
          writer: writer,
        ),
        random: random,
      );

  test('says whose data it is and who wrote it', () {
    final name = named(1);
    final read = StateName.parse(name.text)!;
    expect((read.text, read.book, read.writer), (name.text, book, writer));
    expect(name.text, matches(RegExp(r'^[a-z0-9.-]+$')));
  });

  test('the time is the one that a clock here shows', () {
    final saved = named(DateTime(2026, 12, 31, 10, 24).millisecondsSinceEpoch);
    expect(saved.savedAt, DateTime(2026, 12, 31, 10, 24));
  });

  test('names of one phone sort by their time', () {
    final names = [
      named(5, random: 'z' * 16).text,
      named(40, random: '0' * 16).text,
      named(99999999, random: '0' * 16).text,
    ];
    expect([...names.reversed]..sort(), names);
  });

  test('other files are not ours', () {
    final right = named(1).text;
    for (final text in [
      '',
      'notes.txt',
      right.toUpperCase(),
      '$right.part',
      right.replaceFirst('state', 'picture'),
      right.replaceFirst('.zen', ' (1).zen'),
      right.replaceFirst('b', '/'),
    ]) {
      expect(StateName.parse(text), isNull, reason: text);
    }
  });

  test('what a phone had before it joined is not read as its book', () {
    final before = StateName.of(
      book: book,
      stamp: Stamp.next(now: DateTime(2026), writer: writer),
      random: '1' * 16,
      kind: FileKind.before,
    );
    expect(before.text, startsWith('before.$book.$writer.'));
    expect(StateName.parse(before.text), isNull);
    final read = StateName.parse(before.text, kind: FileKind.before)!;
    expect(
      (read.kind, read.book, read.writer),
      (FileKind.before, book, writer),
    );
    expect(StateName.parse(named(1).text, kind: FileKind.before), isNull);
  });

  test('the last file of every phone comes first', () {
    String of(String writer, int time, {String? of}) => StateName.of(
      book: of ?? book,
      stamp: Stamp.next(
        now: DateTime.fromMillisecondsSinceEpoch(time),
        writer: writer * 16,
      ),
      random: '1' * 16,
    ).text;
    final listed = [
      for (final name in [
        of('a', 1),
        of('b', 2),
        of('a', 9),
        of('a', 8),
        of('a', 8),
        of('c', 99, of: 'x' * 16),
        'notes.txt',
      ])
        (name: name, size: null),
    ];
    expect(
      [for (final name in newestFirst(listed, book)) name.text],
      [of('a', 9), of('b', 2), of('a', 8), of('a', 1)],
    );
  });

  test('a picture has the same key for one book, and another elsewhere', () {
    final key = PictureName.keyOf('cover_1.jpg', book: book);
    expect(PictureName.keyOf('cover_1.jpg', book: book), key);
    expect(PictureName.keyOf('cover_2.jpg', book: book), isNot(key));
    expect(PictureName.keyOf('cover_1.jpg', book: writer), isNot(key));
    final name = PictureName.of(book: book, picture: key, random: '1' * 16);
    expect(name.text, isNot(contains('cover')));
    expect(StateName.parse(name.text), isNull);
    final read = PictureName.parse(name.text)!;
    expect((read.book, read.picture), (book, key));
    expect(PictureName.parse(named(1).text), isNull);
  });
}
