/// The rated workouts, cut into the columns of a timeframe. Moods are
/// optional, so a workout without one is not part of any of this.
library;

import 'calendar.dart';
import 'history.dart';
import 'insights.dart';
import 'periods.dart';

/// One rated workout.
class MoodEntry {
  const MoodEntry({
    required this.workoutId,
    required this.name,
    required this.at,
    required this.mood,
  });
  final String workoutId;
  final String name;
  final DateTime at;

  /// 1 (Bad) to 5 (Great).
  final int mood;

  DateTime get day => DateTime(at.year, at.month, at.day);
}

/// The rated workouts of [newestFirst], oldest first.
List<MoodEntry> moodEntries(List<PastWorkout> newestFirst) => [
  for (final workout in newestFirst.reversed)
    if (workout.mood case final mood?)
      MoodEntry(
        workoutId: workout.id,
        name: workout.name,
        at: workout.startedAt,
        mood: mood.clamp(1, 5),
      ),
];

/// What a column of the picture stands for.
enum MoodUnit { day, week, month }

/// The longest spans with a column for each day, and for each week.
const _mostDays = 31;
const _mostWeekDays = 190;

/// One column: days, a week, or a month, quarter or year (VO8). Only columns
/// with a rated workout exist.
class MoodBin {
  MoodBin({
    required this.from,
    required this.to,
    required this.entries,
    required this.mean,
    this.period,
  });
  final DateTime from;
  final DateTime to;

  /// Null for days and weeks.
  final PeriodUnit? period;

  /// Places in the list of all entries.
  final List<int> entries;

  /// Only compared, never shown.
  final double mean;
}

/// The part of the history a timeframe shows.
class MoodSpan {
  const MoodSpan({
    required this.frame,
    required this.first,
    required this.start,
    required this.today,
    required this.unit,
    required this.entries,
    required this.bins,
  });
  final Timeframe frame;

  /// The day of the first workout.
  final DateTime first;
  final DateTime start;
  final DateTime today;
  final MoodUnit unit;

  /// Places in the list of all entries, oldest first.
  final List<int> entries;

  /// Oldest first.
  final List<MoodBin> bins;

  int get days => daysBetween(start, today) + 1;
}

/// The mean mood of [places]. Only for comparing one time with another.
double moodMean(List<MoodEntry> all, Iterable<int> places) {
  if (places.isEmpty) return 0;
  return places.fold(0, (sum, i) => sum + all[i].mood) / places.length;
}

/// The places of the entries from [from] to [to], both days counted.
List<int> moodsBetween(List<MoodEntry> all, DateTime from, DateTime to) => [
  for (var i = 0; i < all.length; i++)
    if (daysBetween(from, all[i].at) >= 0 && daysBetween(all[i].at, to) >= 0) i,
];

/// [first] is the day of the first workout, rated or not.
MoodSpan moodSpan(
  Timeframe frame,
  List<MoodEntry> all, {
  required DateTime first,
  required DateTime today,
}) {
  final firstDay = DateTime(first.year, first.month, first.day);
  final end = DateTime(today.year, today.month, today.day);
  final back = frame == Timeframe.all
      ? firstDay
      : daysBefore(end, _days(frame));
  final start = back.isBefore(firstDay) || back.isAfter(end) ? firstDay : back;
  final days = daysBetween(start, end) + 1;
  final unit = days <= _mostDays
      ? MoodUnit.day
      : days <= _mostWeekDays
      ? MoodUnit.week
      : MoodUnit.month;
  return MoodSpan(
    frame: frame,
    first: firstDay,
    start: start,
    today: end,
    unit: unit,
    entries: moodsBetween(all, start, end),
    bins: _bins(all, start, end, unit),
  );
}

/// Days before today that the timeframe also shows.
int _days(Timeframe frame) => daysBack(frame) - 1;

List<MoodBin> _bins(
  List<MoodEntry> all,
  DateTime start,
  DateTime end,
  MoodUnit unit,
) {
  final spans = <({DateTime from, DateTime to, PeriodUnit? period})>[];
  if (unit == MoodUnit.month) {
    for (final period in periodsOf(start, end)) {
      spans.add((from: period.from, to: period.to, period: period.unit));
    }
  } else {
    // Weeks count back from today, so that the newest one is a whole one.
    final length = unit == MoodUnit.day ? 1 : 7;
    for (var to = end; !to.isBefore(start); to = daysBefore(to, length)) {
      final from = daysBefore(to, length - 1);
      spans.insert(0, (
        from: from.isBefore(start) ? start : from,
        to: to,
        period: null,
      ));
    }
  }
  return [
    for (final span in spans)
      if (moodsBetween(all, span.from, span.to) case final places
          when places.isNotEmpty)
        MoodBin(
          from: span.from,
          to: span.to,
          period: span.period,
          entries: places,
          mean: moodMean(all, places),
        ),
  ];
}
