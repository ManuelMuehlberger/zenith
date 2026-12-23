/// Calendar arithmetic on local dates.
///
/// Adding a [Duration] of 24 hours is not the same as moving to the next day:
/// the day of a clock change has 23 or 25 hours.
// policy: allow-public-api calendar arithmetic shared by services and insights.
extension CalendarDays on DateTime {
  /// Midnight at the start of this day.
  DateTime get dateOnly => DateTime(year, month, day);

  /// Midnight [days] calendar days after this day.
  DateTime addDays(int days) => DateTime(year, month, day + days);

  /// Midnight on the Monday of this week.
  DateTime get weekStart => addDays(1 - weekday);

  /// Number of calendar days from this day to [other].
  int daysUntil(DateTime other) => DateTime.utc(
    other.year,
    other.month,
    other.day,
  ).difference(DateTime.utc(year, month, day)).inDays;
}
