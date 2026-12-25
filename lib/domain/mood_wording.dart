/// The words of the mood card and page.
library;

import 'insights.dart';
import 'mood.dart';
import 'mood_changes.dart';
import 'mood_groups.dart';
import 'periods.dart';
import 'wording.dart';

const moodFootnote =
    'Compared with your usual mood in this timespan. '
    'A flat mouth means as usual.';

/// `Brighter lately`, `3 moods`, `Your first mood`.
String moodTitle(MoodHead head, Timeframe frame) {
  if (head.rated == 0) return 'No moods yet';
  if (head.rated == 1 && head.inSpan == 1) return 'Your first mood';
  if (head.inSpan == 0) return 'No moods';
  final word = switch (head.trend) {
    MoodTrend.brighter => 'Brighter',
    MoodTrend.darker => 'Darker',
    MoodTrend.steady => 'Steady',
    null => null,
  };
  if (word == null) return countText(head.inSpan, 'mood');
  return frame == Timeframe.all ? '$word lately' : word;
}

/// The line below [moodTitle].
String moodNote(MoodHead head, Timeframe frame) {
  if (head.rated < 2) return 'rate each workout to see patterns';
  if (head.inSpan == 0) return 'none rated in the last ${frame.label}';
  if (head.trend == null) return 'a few more show a pattern';
  final same = head.trend == MoodTrend.steady;
  return switch (head.compare) {
    MoodCompare.weekBefore => '${same ? 'like' : 'than'} the week before',
    MoodCompare.fourWeeksBefore =>
      '${same ? 'like' : 'than'} the 4 weeks before',
    MoodCompare.sixMonthsBefore =>
      '${same ? 'like' : 'than'} the 6 months before',
    MoodCompare.lastThreeMonths => 'the last 3 months, against the 3 before',
    MoodCompare.lastFourWeeks => 'the last 4 weeks, against the 4 before',
    MoodCompare.lately => 'lately, against the time before',
  };
}

/// `after a dark stretch, Jul to Aug 2025`.
String moodTeaserText(MoodChange stretch) {
  final from = stretch.from;
  final to = stretch.to;
  final when = from.year != to.year
      ? 'until ${monthName(to)} ${to.year}'
      : from.month == to.month
      ? '${monthName(from)} ${from.year}'
      : '${_short(from)} to ${_short(to)} ${to.year}';
  return 'after a dark stretch, $when';
}

String _short(DateTime date) => monthName(date).substring(0, 3);

/// `July 2025`, `July to August 2025`.
String moodMonths(DateTime from, DateTime to) {
  final end = '${monthName(to)} ${to.year}';
  if (from.year != to.year) return '${monthName(from)} ${from.year} to $end';
  return from.month == to.month ? end : '${monthName(from)} to $end';
}

/// `Wed 30 Jul`, with the year for past years.
String moodDay(DateTime day, DateTime today) =>
    '${weekdayName(day).substring(0, 3)} ${dateText(day, today)}';

/// Days of a column or a change, months for long spans.
String moodDates(DateTime from, DateTime to, MoodUnit unit, DateTime today) {
  if (unit == MoodUnit.month) return moodMonths(from, to);
  if (from == to) return moodDay(from, today);
  return '${dateText(from, today)} to ${dateText(to, today)}';
}

/// The name of a column.
String moodBinName(MoodBin bin, MoodUnit unit, DateTime today) =>
    switch (bin.period) {
      final period? => periodText(bin.from, bin.to, period),
      null => moodDates(bin.from, bin.to, unit, today),
    };

/// What stands before the column [bin], in a comparison.
String moodBefore(MoodBin bin, MoodUnit unit) => switch (bin.period) {
  PeriodUnit.month => monthName(bin.from),
  PeriodUnit.quarter => 'the quarter before',
  PeriodUnit.year => 'the year before',
  null => unit == MoodUnit.week ? 'the week before' : 'the time before',
};

String moodChangeTitle(MoodChange change) => switch (change.kind) {
  MoodChangeKind.darkest => 'Darkest stretch',
  MoodChangeKind.brightest => 'Brightest stretch',
  MoodChangeKind.drop => 'Biggest drop',
  MoodChangeKind.lift => 'Biggest lift',
  MoodChangeKind.goodRun => '${change.count} good or great in a row',
};

/// When a change was.
String moodChangeText(MoodChange change, MoodUnit unit, DateTime today) {
  final before = change.before;
  final after = change.after;
  if (before == null || after == null) {
    return moodDates(change.from, change.to, unit, today);
  }
  if (unit != MoodUnit.month) {
    return 'from ${moodDates(before.from, before.to, unit, today)}, '
        'to ${moodDates(after.from, after.to, unit, today)}';
  }
  // Within a year its month says enough, the year follows with the second.
  final start =
      before.period == PeriodUnit.month &&
          before.from.month != DateTime.december
      ? monthName(before.from)
      : moodBinName(before, unit, today);
  // A quarter has a "to" of its own.
  final join = before.period == PeriodUnit.quarter ? ', to' : ' to';
  return 'from $start$join ${moodBinName(after, unit, today)}';
}

const _weekdayShort = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _weekdays = [
  'on Mondays',
  'on Tuesdays',
  'on Wednesdays',
  'on Thursdays',
  'on Fridays',
  'on Saturdays',
  'on Sundays',
];
const _timeNames = ['Morning', 'Midday', 'Evening'];
const _times = ['in the morning', 'at midday', 'in the evening'];

String moodGroupTitle(MoodGroupKind kind) => switch (kind) {
  MoodGroupKind.weekday => 'By weekday',
  MoodGroupKind.timeOfDay => 'By time of day',
};

List<String> moodGroupNames(MoodGroupKind kind) =>
    kind == MoodGroupKind.weekday ? _weekdayShort : _timeNames;

/// `Brightest on Saturdays, darkest on Mondays`.
String moodGroupLine(MoodGroup group) {
  final long = group.kind == MoodGroupKind.weekday ? _weekdays : _times;
  return switch ((group.brightest, group.darkest)) {
    (final high?, final low?) =>
      'Brightest ${long[high]}, darkest ${long[low]}',
    (final high?, null) => 'Brightest ${long[high]}',
    (null, final low?) => 'Darkest ${long[low]}',
    (null, null) => 'Much the same',
  };
}
