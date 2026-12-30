import 'dart:math' as math;

import 'breaks.dart';
import 'calendar.dart';
import 'insights.dart';
import 'periods.dart';

/// What one point in the chart of the body weight stands for.
enum WeightStep { day, week, fortnight, month, quarter, year }

/// The entries of one day, or the average of a longer time.
class WeightPoint {
  const WeightPoint({
    required this.step,
    required this.from,
    required this.to,
    required this.first,
    required this.last,
    required this.kg,
  });
  final WeightStep step;

  /// The whole day, one or two weeks, month, quarter or year, up to today at
  /// most.
  final DateTime from;
  final DateTime to;

  /// The days of its first and last entry.
  final DateTime first;
  final DateTime last;

  /// The average of its entries.
  final double kg;

  /// How many days ago it stands: in the middle of its entries.
  double age(DateTime today) =>
      (daysBetween(first, today) + daysBetween(last, today)) / 2;
}

/// The days a chart of the body weight goes over, and how fine it is.
class WeightWindow {
  const WeightWindow._(this.from, this.to, this.step);

  /// [from] and [to] are moved so that there is an entry to show: a chart does
  /// not begin before the first entry or inside a break, and after a break that
  /// is not over it shows the time before it. Breaks do not count
  /// for how fine it is. [entries] are oldest first and not empty.
  factory WeightWindow(
    DateTime from,
    DateTime to, {
    required List<BodyWeightEntry> entries,
    required List<TimeBreak> breaks,
  }) {
    final length = daysBetween(from, to);
    var (start, end) = (from, to);
    // From the newest, as going back over one can lead into the one before.
    for (final rest in breaks.reversed) {
      final open = rest.after == entries.length - 1;
      if (open && start.isAfter(rest.from)) {
        start = daysBefore(rest.from, length);
      } else if (rest.holds(start)) {
        start = rest.to;
      }
      if (!open && rest.holds(end)) end = rest.from;
    }
    if (start.isBefore(entries.first.date)) start = entries.first.date;
    final before = entries.lastWhere(
      (entry) => !entry.date.isAfter(end),
      orElse: () => entries.first,
    );
    if (before.date.isBefore(start)) start = before.date;
    final resting = [
      for (final rest in breaks)
        // By days, as a break that still runs ends at a time of today.
        if (!rest.from.isBefore(start) && daysBetween(rest.to, end) >= 0)
          rest.days,
    ].fold(0, (sum, days) => sum + days);
    final count = entries
        .where((e) => !e.date.isBefore(start) && !e.date.isAfter(end))
        .length;
    return WeightWindow._(start, end, _stepFor(start, end, resting, count));
  }

  factory WeightWindow.of(
    Timeframe frame, {
    required DateTime today,
    required List<BodyWeightEntry> entries,
    required List<TimeBreak> breaks,
  }) => WeightWindow(
    frame == Timeframe.all
        ? entries.first.date
        : daysBefore(today, daysBack(frame) - 1),
    daysBefore(today, 0),
    entries: entries,
    breaks: breaks,
  );

  final DateTime from;
  final DateTime to;
  final WeightStep step;

  /// Single days up to a month, weeks up to about half a year, then what "All"
  /// is cut into on the other pages (VO8). One or two entries are no average:
  /// where a week has no more, it takes two weeks.
  static WeightStep _stepFor(
    DateTime from,
    DateTime to,
    int resting,
    int count,
  ) {
    final days = daysBetween(from, to) + 1 - resting;
    if (days <= _mostDays) return WeightStep.day;
    if (days <= _mostWeeks * 7) {
      return count * 7 >= days * _fullWeek
          ? WeightStep.week
          : WeightStep.fortnight;
    }
    return switch (periodUnitFor(monthsSpanned(from, to))) {
      PeriodUnit.month => WeightStep.month,
      PeriodUnit.quarter => WeightStep.quarter,
      PeriodUnit.year => WeightStep.year,
    };
  }

  static const _mostDays = 31;
  static const _mostWeeks = 27;

  /// Entries in a week that make an average.
  static const _fullWeek = 3;

  bool holds(WeightPoint point, DateTime today) {
    final age = point.age(today);
    return age <= daysBetween(from, today) && age >= daysBetween(to, today);
  }
}

/// The days behind the average [point]: four weeks around one or two weeks, else
/// all of it.
(DateTime, DateTime) daysAround(WeightPoint point, DateTime today) {
  final last = switch (point.step) {
    WeightStep.week => 6,
    WeightStep.fortnight => 13,
    _ => null,
  };
  if (last == null) return (point.from, point.to);
  final ahead = math.min(
    (27 - last) ~/ 2,
    daysBetween(point.from, today) - last,
  );
  final to = daysBefore(point.from, -last - ahead);
  final end = to.isAfter(today) ? daysBefore(today, 0) : to;
  return (daysBefore(end, 27), end);
}

/// All [entries] as points of [step], oldest first. No point goes over a break,
/// or its average would stand where nothing was entered.
List<WeightPoint> weightPoints(
  List<BodyWeightEntry> entries, {
  required List<TimeBreak> breaks,
  required WeightStep step,
  required DateTime today,
}) {
  final ends = {for (final rest in breaks) rest.after};
  final points = <WeightPoint>[];
  var start = 0;
  for (var i = 0; i < entries.length; i++) {
    final (from, to) = _spanOf(entries[i].date, step);
    if (i + 1 < entries.length &&
        !ends.contains(i) &&
        !entries[i + 1].date.isAfter(to)) {
      continue;
    }
    final held = entries.sublist(start, i + 1);
    points.add(
      WeightPoint(
        step: step,
        from: from,
        to: to.isAfter(today) ? daysBefore(today, 0) : to,
        first: held.first.date,
        last: held.last.date,
        kg: held.fold(0.0, (sum, entry) => sum + entry.kg) / held.length,
      ),
    );
    start = i + 1;
  }
  return points;
}

(DateTime, DateTime) _spanOf(DateTime day, WeightStep step) {
  final months = switch (step) {
    WeightStep.day => 0,
    WeightStep.week || WeightStep.fortnight => 0,
    WeightStep.month => 1,
    WeightStep.quarter => 3,
    WeightStep.year => 12,
  };
  if (step == WeightStep.day) return (day, day);
  if (step == WeightStep.week) {
    return (mondayOf(day), daysBefore(mondayOf(day), -6));
  }
  if (step == WeightStep.fortnight) {
    // Always the same pairs of weeks, whatever day it is.
    final monday = mondayOf(day);
    final odd = daysBetween(_aMonday, monday) ~/ 7 % 2;
    final opens = daysBefore(monday, odd * 7);
    return (opens, daysBefore(opens, -13));
  }
  final opens = (day.month - 1) ~/ months * months + 1;
  return (DateTime(day.year, opens), DateTime(day.year, opens + months, 0));
}

/// Before all entries.
final _aMonday = DateTime(2000, 1, 3);
