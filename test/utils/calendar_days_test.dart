import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/utils/calendar_days.dart';

void main() {
  test('days are counted on the calendar, not in hours', () {
    // The clocks change on 2026-03-29 and 2026-10-25 in Europe.
    for (final change in [DateTime(2026, 3, 29), DateTime(2026, 10, 25)]) {
      final before = change.addDays(-1);
      final after = change.addDays(1);

      expect([before.day, after.day], [change.day - 1, change.day + 1]);
      expect([before.hour, after.hour], [0, 0]);
      expect(before.daysUntil(after), 2);
      expect(after.daysUntil(before), -2);
    }
  });

  test('the time of day does not matter', () {
    final late = DateTime(2026, 6, 1, 23, 59);

    expect(late.dateOnly, DateTime(2026, 6));
    expect(late.addDays(30), DateTime(2026, 7));
    expect(late.daysUntil(DateTime(2026, 6, 2, 0, 1)), 1);
  });

  test('a week starts on Monday', () {
    expect(DateTime(2026, 6, 1, 8).weekStart, DateTime(2026, 6));
    expect(DateTime(2026, 6, 7, 8).weekStart, DateTime(2026, 6));
    expect(DateTime(2026, 3, 29, 8).weekStart, DateTime(2026, 3, 23));
  });
}
