import '../../domain/calendar.dart';
import '../../domain/muscle.dart';
import '../../domain/wording.dart';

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
const _weekdays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

/// Muscles that are one thing and take "is".
const _single = {Muscle.chest, Muscle.back, Muscle.core};

/// Exercise names that begin with a person or a place keep their capital.
const _properNames = {
  'Arnold',
  'Bulgarian',
  'Cuban',
  'Jefferson',
  'Kroc',
  'Nordic',
  'Pendlay',
  'Romanian',
  'Russian',
  'Smith',
  'Zercher',
  'Zottman',
};

String monthName(DateTime date) => _months[date.month - 1];

/// `Wednesday 2 December`
String longDayText(DateTime date) =>
    '${_weekdays[date.weekday - 1]} ${date.day} ${monthName(date)}';

/// Why the first card is first, two muscles at most (SU3).
String restedText(List<Muscle> muscles) {
  final names = [
    muscles.first.label,
    for (final muscle in muscles.skip(1).take(1)) muscle.label.toLowerCase(),
  ];
  final one = muscles.length == 1 && _single.contains(muscles.first);
  return '${names.join(' and ')} ${one ? 'is' : 'are'} rested';
}

/// `Last trained on Saturday`, from 7 days on in weeks (SU3).
String lastTrainedText(DateTime done, DateTime today) {
  final days = daysBetween(done, today);
  if (days <= 0) return 'Trained today';
  if (days == 1) return 'Last trained yesterday';
  if (days < 7) return 'Last trained on ${_weekdays[done.weekday - 1]}';
  return 'Last trained ${countText(days ~/ 7, 'week')} ago';
}

/// An exercise name as it reads in the middle of a sentence.
String midSentence(String name) {
  final first = name.split(RegExp('[ -]')).first;
  // `EZ curl` and `T-bar row` keep their capital.
  final abbreviation =
      name.length > 1 && (name[1] == '-' || name[1] != name[1].toLowerCase());
  if (name.isEmpty || abbreviation || _properNames.contains(first)) return name;
  return '${name[0].toLowerCase()}${name.substring(1)}';
}

/// `Bench press, overhead press, lateral raise`
String exerciseListText(List<String> names) =>
    [...names.take(1), ...names.skip(1).map(midSentence)].join(', ');
