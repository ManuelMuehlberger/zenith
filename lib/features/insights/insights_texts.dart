import '../../domain/muscle.dart';
import '../../domain/wording.dart';

// The words the overview needs beyond the shared wording.

const noRecentWorkoutsText = 'No workouts in the last 7 days';
const noGainsText = 'No gains yet';
const notTrainedText = 'Not trained lately';

/// Under a cover: `Today`, `Yesterday`, else `Wed 16`.
String coverDayText(DateTime day, DateTime today) =>
    dayText(day, today).split(' ').take(2).join(' ');

/// Two muscles by name at most (VO7).
String musclesText(List<Muscle> muscles) {
  final named = muscles.take(2).map((muscle) => muscle.label).join(', ');
  return muscles.length > 2 ? '$named and ${muscles.length - 2} more' : named;
}
