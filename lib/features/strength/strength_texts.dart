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
