import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/calendar.dart';
import 'package:zenith/domain/insights.dart';

void main() {
  test('days are counted by date, whatever the time', () {
    expect(
      daysBetween(DateTime(2026, 12, 21, 23, 59), DateTime(2026, 12, 22, 0, 1)),
      1,
    );
    expect(
      daysBetween(DateTime(2026, 12, 22, 0, 1), DateTime(2026, 12, 22, 23, 59)),
      0,
    );
    expect(daysBetween(DateTime(2027, 1, 1), DateTime(2026, 12, 31)), -1);
  });

  test('a change to summer time does not lose a day', () {
    // The clocks in Europe go forward on 29 March 2026.
    expect(daysBetween(DateTime(2026, 3, 28), DateTime(2026, 3, 30)), 2);
    expect(daysBefore(DateTime(2026, 3, 30, 12), 2), DateTime(2026, 3, 28));
  });

  test('a week starts on Monday', () {
    expect(mondayOf(DateTime(2026, 12, 27, 23)), DateTime(2026, 12, 21));
    expect(mondayOf(DateTime(2027, 1, 1)), DateTime(2026, 12, 28));
  });

  test('a change looks back the length of its timeframe', () {
    expect(Timeframe.values.map(daysBack), [7, 28, 182, 100000]);
  });

  test('a workout of 7 days ago lies outside of 7 days', () {
    final today = DateTime(2026, 12, 22);
    final dates = [DateTime(2026, 12, 15)];

    expect(trainedIn(dates, Timeframe.days7, today), isFalse);
    expect(trainedIn(dates, Timeframe.weeks4, today), isTrue);
  });
}
