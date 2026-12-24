import '../../domain/calendar.dart';
import '../../domain/muscle.dart';
import '../../domain/wording.dart';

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
  if (days < 7) return 'Last trained on ${weekdayName(done)}';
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
