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
}
