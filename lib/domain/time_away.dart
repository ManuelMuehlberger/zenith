import 'calendar.dart';
import 'wording.dart';

/// From this long without a workout on it was a break.
const breakAfterDays = 28;

/// From this long on a break is told in months, about three of them.
const _monthsFrom = 91;

/// The days since [lastWorkout], the last finished one of any kind, when that is
/// a break at [today]. Null without a break and without any workout.
int? daysAway(DateTime? lastWorkout, DateTime today) {
  if (lastWorkout == null) return null;
  final days = daysBetween(lastWorkout, today);
  return days < breakAfterDays ? null : days;
}

/// `You last worked out 5 weeks ago.` without the full stop, `4 months ago`
/// from three months on.
String lastWorkedOutText(int days) {
  final length = days < _monthsFrom
      ? countText(days ~/ 7, 'week')
      : countText((days / 30.44).round(), 'month');
  return 'You last worked out $length ago';
}
