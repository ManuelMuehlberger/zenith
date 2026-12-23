import '../../domain/calendar.dart';
import '../../domain/insights.dart';
import '../../domain/profile.dart';
import '../../domain/wording.dart';

const notTrainedText = 'Not trained lately';

/// `+13%`, `−4%`, `Same`, or `Not yet` without a gain. Never `+0%` (GR6).
String percentText(double? percent) {
  if (percent == null) return notYetText;
  final whole = percent.round();
  if (whole == 0) return 'Same';
  return '${whole > 0 ? '+' : ''}${numberText(whole)}%';
}

/// An estimate has no use for decimals.
String wholeWeightText(double kg, WeightUnit unit) =>
    '${numberText(weightIn(kg, unit).round())} ${unit.name}';

/// `26 to 30 kg`, or `30 kg` when both are the same.
String spanText(double fromKg, double toKg, WeightUnit unit) {
  final from = numberText(weightIn(fromKg, unit).round());
  final to = wholeWeightText(toKg, unit);
  return to.startsWith('$from ') ? to : '$from to $to';
}

/// `19 Aug`, with the year for past years.
String shortDayText(DateTime day, DateTime today) {
  // Seen from a later year the wording leaves the weekday out.
  final parts = dayText(day, DateTime(day.year + 1, 6)).split(' ');
  return '${parts[0]} ${parts[1]}${day.year < today.year ? ' ${day.year}' : ''}';
}

/// Whether any of [dates] lies in the timeframe that ends [today].
bool trainedIn(Iterable<DateTime> dates, Timeframe frame, DateTime today) =>
    dates.any((date) => daysBetween(date, today) < daysBack(frame));
