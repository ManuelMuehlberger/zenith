/// What changed in the mood. Always one stretch of time against another, never
/// a verdict about everything.
library;

import 'calendar.dart';
import 'insights.dart';
import 'mood.dart';

/// A difference of the means from which one time is brighter or darker.
const moodStep = 0.25;

/// How far a stretch has to lie from the usual to count.
const _stretchStep = 0.42;
const _stretchWeight = 1.0;
const _stretchWorkouts = 3;

/// A stretch that holds this share of the workouts is no stretch.
const _stretchShare = 0.7;

/// The least step between two columns, and the workouts each needs.
const _jumpStep = 0.7;
const _jumpWorkouts = 3;

/// Good or great this many times in a row is worth a line.
const _runLength = 4;

/// A dark stretch that ended this many days ago is still named on the card.
const _teaserDays = 200;

enum MoodTrend { brighter, darker, steady }

/// What the newer time is measured against.
enum MoodCompare {
  weekBefore,
  fourWeeksBefore,
  sixMonthsBefore,
  lastThreeMonths,
  lastFourWeeks,
  lately,
}

MoodTrend moodTrend(double difference) => difference >= moodStep
    ? MoodTrend.brighter
    : difference <= -moodStep
    ? MoodTrend.darker
    : MoodTrend.steady;

/// The headline. [trend] is null while there is too little to compare.
typedef MoodHead = ({
  int rated,
  int inSpan,
  MoodTrend? trend,
  MoodCompare compare,
});

/// The days of each of the two times, and what they are called.
(int, MoodCompare) _window(MoodSpan span) {
  final whole =
      span.frame == Timeframe.all || daysBetween(span.first, span.start) == 0;
  if (!whole) {
    return switch (span.frame) {
      Timeframe.days7 => (7, MoodCompare.weekBefore),
      Timeframe.weeks4 => (28, MoodCompare.fourWeeksBefore),
      _ => (182, MoodCompare.sixMonthsBefore),
    };
  }
  final days = span.days;
  return days >= 182
      ? (91, MoodCompare.lastThreeMonths)
      : days >= 56
      ? (28, MoodCompare.lastFourWeeks)
      : (days ~/ 2, MoodCompare.lately);
}

MoodHead moodHead(List<MoodEntry> all, MoodSpan span) {
  final (length, compare) = _window(span);
  final today = span.today;
  final now = moodsBetween(all, daysBefore(today, length - 1), today);
  final was = moodsBetween(
    all,
    daysBefore(today, 2 * length - 1),
    daysBefore(today, length),
  );
  final enough = all.length >= 2 && now.length >= 2 && was.length >= 2;
  return (
    rated: all.length,
    inSpan: span.entries.length,
    trend: enough ? moodTrend(moodMean(all, now) - moodMean(all, was)) : null,
    compare: compare,
  );
}

enum MoodChangeKind { darkest, brightest, drop, lift, goodRun }

/// A time that stands out.
class MoodChange {
  const MoodChange(
    this.kind,
    this.from,
    this.to, {
    this.count = 0,
    this.before,
    this.after,
  });
  final MoodChangeKind kind;
  final DateTime from;
  final DateTime to;

  /// The workouts of a good run.
  final int count;

  /// The two columns of a drop or lift.
  final MoodBin? before;
  final MoodBin? after;

  bool get dark =>
      kind == MoodChangeKind.darkest || kind == MoodChangeKind.drop;
}

/// The columns that stand out most above ([sign] 1) or below (-1) the usual of
/// the span, with at least three workouts.
MoodChange? _stretch(List<MoodEntry> all, MoodSpan span, int sign) {
  final usual = moodMean(all, span.entries);
  var best = 0.0;
  var workouts = 0;
  (MoodBin, MoodBin)? ends;
  for (var i = 0; i < span.bins.length; i++) {
    var score = 0.0;
    var count = 0;
    for (var j = i; j < span.bins.length; j++) {
      final bin = span.bins[j];
      score += bin.entries.length * (sign * (bin.mean - usual) - _stretchStep);
      count += bin.entries.length;
      if (count < _stretchWorkouts || score <= _stretchWeight) continue;
      if (ends != null && score <= best) continue;
      best = score;
      workouts = count;
      ends = (span.bins[i], bin);
    }
  }
  if (ends == null || workouts >= span.entries.length * _stretchShare) {
    return null;
  }
  return MoodChange(
    sign < 0 ? MoodChangeKind.darkest : MoodChangeKind.brightest,
    ends.$1.from,
    ends.$2.to,
  );
}

/// The largest step from one column to the next. Days are too few for it.
MoodChange? _jump(MoodSpan span, int sign) {
  if (span.unit == MoodUnit.day) return null;
  MoodChange? found;
  var largest = 0.0;
  for (var i = 1; i < span.bins.length; i++) {
    final before = span.bins[i - 1];
    final after = span.bins[i];
    final step = sign * (after.mean - before.mean);
    final enough =
        before.entries.length >= _jumpWorkouts &&
        after.entries.length >= _jumpWorkouts;
    if (!enough || step < _jumpStep || step <= largest) continue;
    largest = step;
    found = MoodChange(
      sign > 0 ? MoodChangeKind.lift : MoodChangeKind.drop,
      before.from,
      after.to,
      before: before,
      after: after,
    );
  }
  return found;
}

/// The longest run of good and great workouts.
List<int> _goodRun(List<MoodEntry> all, MoodSpan span) {
  var best = <int>[];
  var run = <int>[];
  for (final place in span.entries) {
    if (all[place].mood <= 3) {
      run = [];
      continue;
    }
    run = [...run, place];
    if (run.length > best.length) best = run;
  }
  return best.length >= _runLength ? best : const [];
}

/// Everything that stands out in the span, oldest first.
List<MoodChange> moodChanges(List<MoodEntry> all, MoodSpan span) {
  final brightest = _stretch(all, span, 1);
  final run = _goodRun(all, span);
  // A run that lies mostly in the brightest stretch says the same.
  final covered = brightest == null
      ? 0
      : run.where((i) {
          final day = all[i].day;
          return !day.isBefore(brightest.from) && !day.isAfter(brightest.to);
        }).length;
  final found = [
    ?_stretch(all, span, -1),
    ?brightest,
    ?_jump(span, 1),
    ?_jump(span, -1),
    if (run.isNotEmpty && covered <= run.length / 2)
      MoodChange(
        MoodChangeKind.goodRun,
        all[run.first].day,
        all[run.last].day,
        count: run.length,
      ),
  ];
  // Stable: with the same start the order above stays.
  final order = [for (var i = 0; i < found.length; i++) (i, found[i])]
    ..sort((a, b) {
      final byStart = a.$2.from.compareTo(b.$2.from);
      return byStart != 0 ? byStart : a.$1.compareTo(b.$1);
    });
  return [for (final (_, change) in order) change];
}

/// The dark stretch the card of "All" names when it has become brighter since.
MoodChange? moodTeaser(
  MoodHead head,
  List<MoodChange> changes,
  DateTime today,
) {
  if (head.trend != MoodTrend.brighter) return null;
  for (final change in changes) {
    if (change.kind == MoodChangeKind.darkest &&
        daysBetween(change.to, today) < _teaserDays) {
      return change;
    }
  }
  return null;
}
