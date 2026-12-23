import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/models/insights.dart';
import 'package:zenith/services/insights/insights_timeframe_resolver.dart';

void main() {
  List<InsightsSlot> slots(
    DateTime referenceDate,
    InsightsGrouping grouping, {
    int monthsBack = 1,
    int? weeksBack,
  }) => InsightsTimeframeResolver.slots(
    referenceDate: referenceDate,
    monthsBack: monthsBack,
    weeksBack: weeksBack,
    grouping: grouping,
  );

  test('a week has seven days and ends on the reference day', () {
    final days = slots(
      DateTime(2026, 5, 13, 18),
      InsightsGrouping.day,
      weeksBack: 1,
    );

    expect(days, hasLength(7));
    expect(days.first.start, DateTime(2026, 5, 7));
    expect(days.last.end, DateTime(2026, 5, 14));
  });

  test('a month starts on its first day', () {
    final days = slots(DateTime(2026, 5, 11, 18), InsightsGrouping.day);

    expect(days, hasLength(11));
    expect(days.first.start, DateTime(2026, 5));
  });

  test('weeks start on Monday and include the reference day', () {
    final weeks = slots(
      DateTime(2026, 5, 11),
      InsightsGrouping.week,
      monthsBack: 3,
    );

    expect(weeks, hasLength(13));
    expect(weeks.first.start, DateTime(2026, 2, 16));
    expect(weeks.last.start, DateTime(2026, 5, 11));
  });

  test('months cross the end of the year', () {
    final months = slots(
      DateTime(2026, 2, 28),
      InsightsGrouping.month,
      monthsBack: 4,
    );

    expect(months.map((month) => month.start), [
      DateTime(2025, 11),
      DateTime(2025, 12),
      DateTime(2026),
      DateTime(2026, 2),
    ]);
  });

  // The clocks change on 2026-03-29 and 2026-10-25 in Europe.
  test('slots stay on midnight and touch each other on clock changes', () {
    for (final date in [DateTime(2026, 4, 10), DateTime(2026, 11, 10)]) {
      for (final grouping in InsightsGrouping.values) {
        final all = slots(date, grouping, monthsBack: 2);
        for (final (index, slot) in all.indexed) {
          expect(slot.start.hour, 0, reason: '$grouping ${slot.start}');
          if (index > 0) {
            expect(slot.start, all[index - 1].end, reason: '$grouping');
          }
        }
        expect(all.where((slot) => slot.contains(date)), [all.last]);
      }
    }
  });

  test('charts end at the newest entry, but not in the future', () {
    final now = DateTime(2026, 6, 10);
    final may = DateTime(2026, 5, 1);

    DateTime reference(List<DateTime> dates) =>
        InsightsTimeframeResolver.referenceDate(dates, now);
    expect(reference([may, DateTime(2026, 4)]), may);
    expect(reference([may, DateTime(2026, 7)]), now);
    expect(reference([]), now);
  });
}
