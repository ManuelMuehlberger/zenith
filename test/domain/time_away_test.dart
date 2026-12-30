import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/time_away.dart';

void main() {
  final today = DateTime(2026, 12, 30, 7);

  test('a break counts from 28 days on, by the calendar', () {
    expect(daysAway(DateTime(2026, 12, 3, 1), today), isNull);
    expect(daysAway(DateTime(2026, 12, 2, 23), today), 28);
  });

  test('without a finished workout there is no break', () {
    expect(daysAway(null, today), isNull);
  });

  test('weeks below three months, months from there', () {
    String ago(int days) => lastWorkedOutText(days);
    expect(ago(28), 'You last worked out 4 weeks ago');
    expect(ago(35), 'You last worked out 5 weeks ago');
    expect(ago(90), 'You last worked out 12 weeks ago');
    expect(ago(91), 'You last worked out 3 months ago');
    expect(ago(121), 'You last worked out 4 months ago');
    expect(ago(800), 'You last worked out 26 months ago');
  });
}
