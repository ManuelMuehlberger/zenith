import 'dart:math' as math;

import 'calendar.dart';
import 'wording.dart';

/// A long time without an entry, such as a workout or a body weight.
class TimeBreak {
  TimeBreak({required this.after, required this.from, required this.to});

  /// The place of the entry before it.
  final int after;
  final DateTime from;

  /// The day of the next entry, or today.
  final DateTime to;

  late final int days = daysBetween(from, to);

  /// `6 weeks`, `12 months`, `3 years`
  String get length {
    final months = (days / 30.44).round();
    if (days < 60) return countText(days ~/ 7, 'week');
    if (months < 24) return countText(months, 'month');
    return countText(months ~/ 12, 'year');
  }

  /// Whether [day] is inside, neither the first nor the last day.
  bool holds(DateTime day) => day.isAfter(from) && day.isBefore(to);
}

/// The days that make a break for something done on [dates], oldest first: six
/// weeks, unless entries are always that rare. Half a year is one in any case.
int breakDays(List<DateTime> dates) {
  final gaps = [
    for (var i = 1; i < dates.length; i++) daysBetween(dates[i - 1], dates[i]),
  ]..sort();
  // The shorter one of two, as the longer one can be the break itself.
  final usual = gaps.isEmpty ? 0 : gaps[(gaps.length - 1) ~/ 2];
  return math.min(182, math.max(42, 4 * usual));
}

/// The breaks between [dates], oldest first, and after the last one up to
/// [today]. Where [dates] are only some of all entries, [least] is the
/// [breakDays] of all of them.
List<TimeBreak> breaksIn(List<DateTime> dates, DateTime today, {int? least}) {
  final days = least ?? breakDays(dates);
  return [
    for (var i = 0; i < dates.length; i++)
      TimeBreak(
        after: i,
        from: dates[i],
        to: i + 1 < dates.length ? dates[i + 1] : today,
      ),
  ].where((rest) => rest.days >= days).toList();
}
