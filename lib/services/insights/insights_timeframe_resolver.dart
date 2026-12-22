import '../../models/insights.dart';
import '../../utils/calendar_days.dart';

// policy: allow-public-api one bar or point of an insights chart.
/// A chart slot. [end] is the start of the next slot.
typedef InsightsSlot = ({DateTime start, DateTime end});

// policy: allow-public-api used with the slots of every trend provider.
extension InsightsSlotContains on InsightsSlot {
  bool contains(DateTime date) => !date.isBefore(start) && date.isBefore(end);
}

/// Decides which days, weeks or months an insight covers.
class InsightsTimeframeResolver {
  /// Consecutive slots, oldest first. The last one contains [referenceDate].
  static List<InsightsSlot> slots({
    required DateTime referenceDate,
    required int monthsBack,
    int? weeksBack,
    required InsightsGrouping grouping,
  }) {
    if (weeksBack == 1) {
      return _daySlots(referenceDate.addDays(-6), referenceDate);
    }
    final firstMonth = DateTime(
      referenceDate.year,
      referenceDate.month - (monthsBack - 1),
    );
    switch (grouping) {
      case InsightsGrouping.day:
        return _daySlots(firstMonth, referenceDate);
      case InsightsGrouping.week:
        final count = (monthsBack * 4.33).ceil();
        final first = referenceDate.weekStart.addDays(-7 * (count - 1));
        return [
          for (var i = 0; i < count; i++)
            (start: first.addDays(7 * i), end: first.addDays(7 * (i + 1))),
        ];
      case InsightsGrouping.month:
        return [
          for (var i = 0; i < monthsBack; i++)
            (
              start: DateTime(firstMonth.year, firstMonth.month + i),
              end: DateTime(firstMonth.year, firstMonth.month + i + 1),
            ),
        ];
    }
  }

  static List<InsightsSlot> _daySlots(DateTime first, DateTime last) => [
    for (var i = 0; i <= first.daysUntil(last); i++)
      (start: first.addDays(i), end: first.addDays(i + 1)),
  ];

  /// The newest of [dates], but never later than [now]. Charts end there, so
  /// they still show data after a break.
  static DateTime referenceDate(Iterable<DateTime> dates, DateTime now) {
    final newest = dates.fold<DateTime?>(
      null,
      (latest, date) => latest == null || date.isAfter(latest) ? date : latest,
    );
    return newest == null || newest.isAfter(now) ? now : newest;
  }

  static InsightsGrouping resolveGrouping({
    required int monthsBack,
    int? weeksBack,
    InsightsGrouping? grouping,
  }) {
    if (grouping != null) {
      return grouping;
    }
    if (weeksBack == 1 || monthsBack == 1) {
      return InsightsGrouping.day;
    }
    if (monthsBack <= 6) {
      return InsightsGrouping.week;
    }
    return InsightsGrouping.month;
  }

  /// A one-week chart has one slot per day instead of whole months.
  static int? weeksBackFor({
    required String timeframe,
    required int monthsBack,
  }) => timeframe == '1W' && monthsBack <= 1 ? 1 : null;

  static String exerciseInsightsCacheKey({
    required String exerciseName,
    required int monthsBack,
    required int? weeksBack,
    required InsightsGrouping grouping,
  }) {
    return 'exercise_${exerciseName.trim().toLowerCase()}_${monthsBack}m_${weeksBack ?? 0}w_${grouping.name}';
  }
}
