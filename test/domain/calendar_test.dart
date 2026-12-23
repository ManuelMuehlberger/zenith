import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/calendar.dart';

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
}
