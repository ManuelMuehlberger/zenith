import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/breaks.dart';

final _today = DateTime(2026, 12, 22, 18);

List<TimeBreak> _breaks(List<int> ago) => breaksIn([
  for (final days in ago) _today.subtract(Duration(days: days)),
], _today);

void main() {
  test('starts at six weeks for something done every week', () {
    expect(_breaks([69, 62, 55, 48, 41]), isEmpty);
    expect(_breaks([69, 62, 55, 48, 6]).single.after, 3);
    expect(_breaks([69, 62, 55, 49, 42]).single.after, 4);
    expect(_breaks([]), isEmpty);
  });

  test('takes longer for something that is always rare', () {
    expect(_breaks([600, 540, 480, 300, 240, 180, 120, 60]), isEmpty);
    expect(_breaks([600, 540, 480, 290, 240, 180, 120, 60]).single.after, 2);
    // Two entries far apart are one all the same.
    expect(_breaks([181, 0]), isEmpty);
    expect(_breaks([182, 0]).single.days, 182);
  });

  test('one long break among a few entries is not what is usual', () {
    expect(_breaks([173, 164, 2]).single.after, 1);
  });

  test('some of the entries are judged by all of them', () {
    final some = [
      for (final ago in [164, 2]) _today.subtract(Duration(days: ago)),
    ];

    expect(breaksIn(some, _today), isEmpty);
    expect(breaksIn(some, _today, least: 42).single.days, 162);
  });

  test('says how long it was', () {
    String text(int days) => TimeBreak(
      after: 0,
      from: DateTime(2023),
      to: DateTime(2023, 1, 1 + days),
    ).length;

    expect(text(42), '6 weeks');
    expect(text(59), '8 weeks');
    expect(text(61), '2 months');
    expect(text(365), '12 months');
    expect(text(800), '2 years');
  });

  test('holds the days between its ends', () {
    final rest = TimeBreak(
      after: 0,
      from: DateTime(2026),
      to: DateTime(2026, 3),
    );

    expect(rest.holds(DateTime(2026, 2)), isTrue);
    expect(rest.holds(DateTime(2026)), isFalse);
    expect(rest.holds(DateTime(2026, 3)), isFalse);
  });
}
