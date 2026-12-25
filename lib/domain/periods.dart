import 'dart:math';

import 'calendar.dart';
import 'insights.dart';

/// What "All" cuts the history into.
enum PeriodUnit {
  month(1),
  quarter(3),
  year(12);

  const PeriodUnit(this.months);
  final int months;
}

/// Months up to 36 months, quarters up to 120, then years.
PeriodUnit periodUnitFor(int months) => months <= 36
    ? PeriodUnit.month
    : months <= 120
    ? PeriodUnit.quarter
    : PeriodUnit.year;

/// The calendar months from [first] to [today], both counted.
int monthsSpanned(DateTime first, DateTime today) =>
    max(1, (today.year - first.year) * 12 + today.month - first.month + 1);

/// One month, quarter or year, cut to the history: it starts with the first
/// workout at the earliest and ends today at the latest.
class Period {
  const Period({required this.from, required this.to, required this.unit});
  final DateTime from;
  final DateTime to;
  final PeriodUnit unit;

  int get days => daysBetween(from, to) + 1;
}

/// The periods from the first workout to [today], oldest first.
List<Period> periodsOf(DateTime first, DateTime today) {
  final start = DateTime(first.year, first.month, first.day);
  final end = DateTime(today.year, today.month, today.day);
  if (start.isAfter(end)) return const [];
  final unit = periodUnitFor(monthsSpanned(start, end));
  final periods = <Period>[];
  var from = start;
  while (!from.isAfter(end)) {
    // The first month of the quarter or year that holds [from].
    final opens = (from.month - 1) ~/ unit.months * unit.months + 1;
    final next = DateTime(from.year, opens + unit.months);
    final last = daysBefore(next, 1);
    periods.add(
      Period(from: from, to: last.isAfter(end) ? end : last, unit: unit),
    );
    from = next;
  }
  return List.unmodifiable(periods);
}

/// The weeks an average over [days] is divided by: the real number, at least
/// one.
double weeksOf(int days) => max(days, 7) / 7;

/// The timeframe the Insights pages show (HD3). Without a choice it is 4 weeks
/// once the [first] workout is 28 days old, else 7 days. In the first week only
/// "All" can be chosen besides 7 days, so anything else shows 7 days.
Timeframe shownTimeframe(
  Timeframe? chosen, {
  required DateTime? first,
  required DateTime today,
}) {
  if (first == null) return Timeframe.days7;
  final age = daysBetween(first, today);
  if (chosen == null) {
    return age >= daysBack(Timeframe.weeks4)
        ? Timeframe.weeks4
        : Timeframe.days7;
  }
  return age < 7 && chosen != Timeframe.all ? Timeframe.days7 : chosen;
}
