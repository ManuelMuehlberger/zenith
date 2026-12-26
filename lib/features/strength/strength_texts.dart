import '../../domain/profile.dart';
import '../../domain/wording.dart';

const notTrainedText = 'Not trained lately';

/// `26 to 30 kg`, or `30 kg` when both are the same.
String spanText(double fromKg, double toKg, WeightUnit unit) {
  final from = numberText(shownEstimate(fromKg, unit));
  final to = wholeWeightText(toKg, unit);
  return to.startsWith('$from ') ? to : '$from to $to';
}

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
