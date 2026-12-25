import '../../domain/calendar.dart';
import '../../domain/insights.dart';
import '../../domain/profile.dart';
import '../../domain/wording.dart';

const notTrainedText = 'Not trained lately';

/// An estimate has no use for decimals.
String wholeWeightText(double kg, WeightUnit unit) =>
    '${numberText(weightIn(kg, unit).round())} ${unit.name}';

/// `26 to 30 kg`, or `30 kg` when both are the same.
String spanText(double fromKg, double toKg, WeightUnit unit) {
  final from = numberText(weightIn(fromKg, unit).round());
  final to = wholeWeightText(toKg, unit);
  return to.startsWith('$from ') ? to : '$from to $to';
}

/// Whether any of [dates] lies in the timeframe that ends [today].
bool trainedIn(Iterable<DateTime> dates, Timeframe frame, DateTime today) =>
    dates.any((date) => daysBetween(date, today) < daysBack(frame));

/// A share as the page writes it: `+12%`, `Same`.
String shareText(double share) => percentText(share * 100);

/// An exercise done once has only its start.
const startText = 'start';

/// `15 Dec`
String shortDayText(DateTime day) =>
    '${day.day} ${monthName(day).substring(0, 3)}';

/// `Jan 2025`
String shortMonthText(DateTime day) =>
    '${monthName(day).substring(0, 3)} ${day.year}';

/// `January 2025`
String monthYearText(DateTime day) => '${monthName(day)} ${day.year}';

/// How long an exercise was left out: `6 weeks off`, `12 months off`,
/// `3 years off`.
String breakText(DateTime from, DateTime to) {
  final days = daysBetween(from, to);
  final months = (days / 30.44).round();
  if (days < 60) return '${countText(days ~/ 7, 'week')} off';
  if (months < 24) return '${countText(months, 'month')} off';
  return '${countText(months ~/ 12, 'year')} off';
}
