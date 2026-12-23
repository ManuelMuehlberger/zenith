import '../../domain/calendar.dart';
import '../../domain/insights.dart';
import '../../domain/muscle.dart';
import '../../domain/profile.dart';
import '../../domain/wording.dart';

// The words the overview needs beyond the shared wording.

const noRecentWorkoutsText = 'No workouts in the last 7 days';
const noGainsText = 'No gains yet';
const notTrainedText = 'Not trained lately';

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// `1 Dec`. Seen from a later year the wording leaves the weekday out.
String shortDateText(DateTime day) =>
    dayText(day, DateTime(day.year + 1, 6)).split(' ').take(2).join(' ');

/// Under a cover: `Today`, `Yesterday`, else `Wed 16`.
String coverDayText(DateTime day, DateTime today) =>
    dayText(day, today).split(' ').take(2).join(' ');

/// The read label of a calendar day, `Thu 26 November`.
String longDayText(DateTime day) =>
    '${_weekdays[day.weekday - 1]} ${day.day} ${_months[day.month - 1]}';

/// `+13%`, `−4%`, `Same`, or `Not yet` without a gain. Never `+0%` (GR6).
String percentText(double? percent) {
  if (percent == null) return notYetText;
  final whole = percent.round();
  if (whole == 0) return 'Same';
  return '${whole > 0 ? '+' : ''}${numberText(whole)}%';
}

/// What a change over [frame] is measured in. Six months name the month it
/// starts in, unless the data reaches back further than that.
String spanText(Timeframe frame, DateTime? from, DateTime today) {
  if (frame != Timeframe.months6 ||
      from == null ||
      daysBetween(from, today) >= daysBack(frame)) {
    return 'in ${frame.label}';
  }
  return 'since ${_months[from.month - 1]}';
}

/// `+0.3 kg in 7 days`, with a real minus.
String weightChangeText(double changeKg, WeightUnit unit, String span) {
  final amount = bodyWeightText(changeKg.abs(), unit, withUnit: false);
  if (double.parse(amount) == 0) return 'Same $span';
  return '${changeKg < 0 ? '−' : '+'}$amount ${unit.name} $span';
}

/// Two muscles by name at most (VO7).
String musclesText(List<Muscle> muscles) {
  final named = muscles.take(2).map((muscle) => muscle.label).join(', ');
  return muscles.length > 2 ? '$named and ${muscles.length - 2} more' : named;
}
