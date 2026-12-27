/// Day arithmetic on calendar days. The time of day and summer time do not
/// count.
library;

import 'insights.dart';

/// Days from [from] to [to], negative when [to] is earlier.
int daysBetween(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

/// The start of the day [days] before [date].
DateTime daysBefore(DateTime date, int days) =>
    DateTime(date.year, date.month, date.day - days);

/// The Monday of the calendar week of [date].
DateTime mondayOf(DateTime date) => daysBefore(date, date.weekday - 1);

/// How far a change over [frame] looks back. Longer than the blocks of the
/// volume for six months. "All" looks back to the first value.
int daysBack(Timeframe frame) => switch (frame) {
  Timeframe.days7 => 7,
  Timeframe.weeks4 => 28,
  Timeframe.months6 => 182,
  // Further back than any history.
  Timeframe.all => 100000,
};

/// Whether any of [dates] lies in the timeframe that ends [today].
bool trainedIn(Iterable<DateTime> dates, Timeframe frame, DateTime today) =>
    dates.any((date) => daysBetween(date, today) < daysBack(frame));
