import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/sync/stamp.dart';

void main() {
  final a = 'a' * 16;
  final b = 'b' * 16;
  final noon = DateTime.utc(2026, 12, 31, 12);

  test('a stamp sorts by its time, then its counter, then its writer', () {
    final first = Stamp.next(now: noon, writer: b);
    final second = Stamp.next(now: noon, writer: a, last: first);
    final third = Stamp.next(
      now: noon.add(const Duration(milliseconds: 1)),
      writer: a,
      last: second,
    );
    expect([third, first, second]..sort(), [first, second, third]);
    expect(Stamp.next(now: noon, writer: a).compareTo(first), isNegative);
    expect(Stamp.writerOf(second), a);
    expect([first, second, third].every(Stamp.isValid), isTrue);
  });

  test('whatever the clock says, the next one is later', () {
    var last = Stamp.next(now: DateTime.utc(2099), writer: a);
    for (final now in [noon, DateTime.utc(1960), DateTime.utc(9999), noon]) {
      final next = Stamp.next(now: now, writer: b, last: last);
      expect(next.compareTo(last), isPositive);
      expect(Stamp.isValid(next), isTrue);
      last = next;
    }
  });

  test('a full counter goes on with the time', () {
    final full = '${Stamp.next(now: noon, writer: a).substring(0, 9)}-zzzz-$a';
    final next = Stamp.next(now: noon, writer: a, last: full);
    expect(next.compareTo(full), isPositive);
    expect(Stamp.isValid(next), isTrue);
  });

  test('it is the time in UTC, not that of the place', () {
    final here = DateTime.fromMillisecondsSinceEpoch(1800000000000);
    expect(
      Stamp.next(now: here, writer: a),
      Stamp.next(now: here.toUtc(), writer: a),
    );
  });

  test('other texts are no stamps', () {
    final right = Stamp.next(now: noon, writer: a);
    for (final text in [
      '',
      'x$right',
      right.toUpperCase(),
      'zzzzzzzzz-0000-$a',
    ]) {
      expect(Stamp.isValid(text), isFalse, reason: text);
    }
    expect(Stamp.isWriter(a), isTrue);
    expect(Stamp.isWriter('a'), isFalse);
  });

  test('says when it was, in UTC', () {
    final now = DateTime(2026, 12, 31, 18, 15, 1, 5);
    final stamp = Stamp.next(now: now, writer: 'a' * 16);
    expect(Stamp.dateOf(stamp), now.toUtc());
    expect(Stamp.dateOf(Stamp.timeOf(stamp)), now.toUtc());
  });
}
