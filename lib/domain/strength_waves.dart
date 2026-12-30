import 'dart:math' as math;

import 'breaks.dart';
import 'calendar.dart';
import 'insights.dart';
import 'muscle.dart';

// The waves of strength, ST8 and ST9 of the design. Pure functions over the
// report, no clock and no store.

/// The steps of a wave across its picture.
const waveSteps = 84;

/// The steps that a break takes, as wide as a fold of the other charts.
const foldSteps = 11;

/// The steps of a time between two breaks, and of the one after the last.
const _leastSteps = 2.0;
const _newestSteps = 6.0;

/// The waves of one picture, at most.
const waveLimit = 5;

/// 1 at the first workout with the exercise. Before it, it was 1 too.
double ratioOn(ExerciseStrength exercise, DateTime day) {
  var value = 1.0;
  for (final point in exercise.points) {
    if (daysBetween(point.date, day) < 0) {
      break;
    }
    value = 1 + point.percent / 100;
  }
  return value;
}

/// The time a picture shows, up to today.
class WaveSpan {
  WaveSpan._(
    this.from,
    this.today, {
    required this.sinceStart,
    required List<DateTime> trained,
    required int fold,
  }) : _axis = FoldedAxis(
         from,
         today,
         dates: trained,
         width: waveSteps.toDouble(),
         fold: fold.toDouble(),
         least: _leastSteps,
         newest: _newestSteps,
         whole: true,
       );

  /// The timeframe, or the whole history where that is shorter. [exercises]
  /// is not empty. A long time without any workout of [trained] takes [fold]
  /// steps instead of its real length.
  factory WaveSpan(
    Iterable<ExerciseStrength> exercises,
    Timeframe frame,
    DateTime today, {
    List<DateTime> trained = const [],
    int fold = foldSteps,
  }) {
    final day = DateTime(today.year, today.month, today.day);
    var first = day;
    for (final exercise in exercises) {
      final date = exercise.points.first.date;
      if (date.isBefore(first)) {
        first = DateTime(date.year, date.month, date.day);
      }
    }
    final start = daysBefore(day, daysBack(frame));
    final shorter = frame == Timeframe.all || !start.isAfter(first);
    return WaveSpan._(
      shorter ? first : start,
      day,
      sinceStart: shorter,
      trained: trained,
      fold: fold,
    );
  }

  final FoldedAxis _axis;

  /// The long times without any workout, in steps.
  List<AxisFold> get folds => _axis.folds;

  final DateTime from;
  final DateTime today;

  /// Whether it starts with the first workout.
  final bool sinceStart;

  int get days => math.max(1, daysBetween(from, today));

  /// The day at [share] of the way from the start to today.
  DateTime dayAt(double share) => daysBefore(
    today,
    days - daysToStep(share.clamp(0.0, 1.0) * waveSteps).round(),
  );

  /// The days from the start to the step [step].
  double daysToStep(double step) =>
      folds.isEmpty ? days * step / waveSteps : _axis.daysAt(step);

  /// The step at which [day] lies.
  double stepOf(DateTime day) => folds.isEmpty
      ? daysBetween(from, day) / days * waveSteps
      : _axis.placeOf(day);

  /// The long time without any workout that [day] lies in.
  TimeBreak? breakOn(DateTime day) =>
      folds.where((fold) => fold.rest.holds(day)).firstOrNull?.rest;

  /// The workouts of the exercise in this time.
  Iterable<StrengthPoint> pointsOf(ExerciseStrength exercise) =>
      exercise.points.where((point) {
        final age = daysBetween(from, point.date);
        return age > 0 || (sinceStart && age >= 0);
      });
}

/// Whether any exercise was done twice, else nothing can grow yet.
bool anyRepeated(Iterable<ExerciseStrength> exercises) =>
    exercises.any((exercise) => exercise.points.length > 1);

/// Most often done first, then the most sets.
List<ExerciseStrength> _byOften(
  Iterable<ExerciseStrength> exercises,
  Iterable<StrengthPoint> Function(ExerciseStrength) points,
) {
  final counted = [
    for (final (index, exercise) in exercises.indexed)
      (
        exercise: exercise,
        index: index,
        times: points(exercise).length,
        sets: points(exercise).fold(0, (sum, point) => sum + point.sets),
      ),
  ];
  counted.sort((a, b) {
    if (a.times != b.times) return b.times - a.times;
    return a.sets != b.sets ? b.sets - a.sets : a.index - b.index;
  });
  return [for (final entry in counted) entry.exercise];
}

/// The exercises drawn as waves. Without [muscle] the most done one of each
/// muscle, filled up with the next ones when there are fewer than three.
List<ExerciseStrength> pickWaves(
  List<ExerciseStrength> exercises,
  WaveSpan span, {
  Muscle? muscle,
}) {
  final repeated = anyRepeated(exercises);
  final done = _byOften([
    for (final exercise in exercises)
      if (span.pointsOf(exercise).isNotEmpty &&
          (!repeated || exercise.points.length > 1))
        exercise,
  ], span.pointsOf);
  if (muscle != null) {
    return done
        .where((e) => e.exercise.main == muscle)
        .take(waveLimit)
        .toList();
  }
  final chosen = <ExerciseStrength>[];
  for (final exercise in done) {
    if (chosen.length == waveLimit) break;
    if (chosen.every((e) => e.exercise.main != exercise.exercise.main)) {
      chosen.add(exercise);
    }
  }
  if (chosen.length >= 3) return chosen;
  for (final exercise in done) {
    if (chosen.length < waveLimit && !chosen.contains(exercise)) {
      chosen.add(exercise);
    }
  }
  return chosen;
}

/// The [count] most done exercises of all time, the largest gain first.
List<ExerciseStrength> mostDone(List<ExerciseStrength> exercises, int count) {
  final often = _byOften(exercises, (e) => e.points).take(count).toList();
  double last(ExerciseStrength e) => e.points.last.percent;
  return often..sort((a, b) => last(b).compareTo(last(a)));
}

/// The average of the exercises on [day] against the one on [from], as a share.
double averageGain(
  Iterable<ExerciseStrength> exercises,
  DateTime from,
  DateTime day,
) {
  var (start, end) = (0.0, 0.0);
  for (final exercise in exercises) {
    start += ratioOn(exercise, from);
    end += ratioOn(exercise, day);
  }
  return start == 0 ? 0 : end / start - 1;
}

/// The average gain of all exercises of each muscle, as in its headline, for
/// the muscles trained in the [span].
Map<Muscle, double> muscleGains(
  List<ExerciseStrength> exercises,
  WaveSpan span, [
  DateTime? day,
]) {
  final groups = <Muscle, List<ExerciseStrength>>{};
  for (final exercise in exercises) {
    final muscle = exercise.exercise.main;
    if (muscle == null) continue;
    groups.putIfAbsent(muscle, () => []).add(exercise);
  }
  return {
    for (final muscle in Muscle.values)
      if (groups[muscle] case final group?
          when group.any((e) => span.pointsOf(e).isNotEmpty))
        muscle: averageGain(group, span.from, day ?? span.today),
  };
}

/// Each pass mixes a value with its neighbours, the ends and [kept] stay.
List<double> _smoothed(List<double> values, [bool Function(int i)? kept]) {
  var result = values;
  for (var pass = 0; pass < 4; pass++) {
    final before = result;
    result = [
      for (final (i, value) in before.indexed)
        i > 0 && i < before.length - 1 && !(kept?.call(i) ?? false)
            ? (before[i - 1] + 2 * value + before[i + 1]) / 4
            : value,
    ];
  }
  return result;
}

/// The curve of an exercise over the [span], one value for each step.
List<double> waveCurve(ExerciseStrength exercise, WaveSpan span) {
  final base = ratioOn(exercise, span.from);
  final last = 1 + exercise.points.last.percent / 100;
  final length = span.days;
  final knots = <(int, double)>[
    (0, base),
    for (final point in exercise.points)
      if (daysBetween(span.from, point.date) > 0)
        (daysBetween(span.from, point.date), 1 + point.percent / 100),
    (length, last),
  ];
  var next = 1;
  final values = [
    for (var step = 0; step <= waveSteps; step++)
      () {
        final day = span.daysToStep(step.toDouble());
        while (next < knots.length - 1 && knots[next].$1 < day) {
          next++;
        }
        final ((a, x), (b, y)) = (knots[next - 1], knots[next]);
        if (b <= a) return y;
        return x + (y - x) * ((day - a) / (b - a)).clamp(0.0, 1.0);
      }(),
  ];
  // The two sides of a break stay as they are.
  return _smoothed(
    values,
    (i) => span.folds.any((fold) => i >= fold.from && i <= fold.to),
  );
}

int _stepOf(DateTime day, WaveSpan span) => span.stepOf(day).round();

/// The steps of its curve that lie in a long time without the exercise. The
/// steps closest to a workout do not.
Set<int> restSteps(ExerciseStrength exercise, WaveSpan span) {
  int step(DateTime day) => _stepOf(day, span);
  final dates = [for (final point in exercise.points) point.date];
  return {
    for (final rest in breaksIn(dates, span.today))
      for (
        var k = math.max(0, step(rest.from) + 1);
        k <= waveSteps && (k < step(rest.to) || rest.after == dates.length - 1);
        k++
      )
        k,
  };
}

/// The steps at which every exercise that had begun by then rests, for what
/// is drawn of all of them together.
Set<int> allRestSteps(Iterable<ExerciseStrength> exercises, WaveSpan span) {
  final each = [
    for (final exercise in exercises)
      (
        first: _stepOf(exercise.points.first.date, span),
        rests: restSteps(exercise, span),
      ),
  ];
  bool allRest(int k) {
    final begun = each.where((exercise) => exercise.first <= k);
    return begun.isNotEmpty && begun.every((e) => e.rests.contains(k));
  }

  return {
    for (var k = 0; k <= waveSteps; k++)
      if (allRest(k)) k,
  };
}

/// The gain of the average of [curves] at each step. It is the average of the
/// very curves that are drawn, so it never steps where they slope.
List<double> averageCurve(List<List<double>> curves) {
  if (curves.isEmpty) return List.filled(waveSteps + 1, 0);
  double sum(int step) => curves.fold(0, (total, c) => total + c[step]);
  final start = sum(0);
  return [for (var step = 0; step <= waveSteps; step++) sum(step) / start - 1];
}

/// How a wave of the card for "All" swells along its way: 0 at the start,
/// today the smaller the smaller the gain, 1 from +140% on. [values] are
/// ratios, oldest first.
double Function(double share) growthOf(List<double> values) {
  var most = 0.0;
  final smooth = _smoothed([for (final v in values) most = math.max(most, v)]);
  final gain = smooth.last - 1;
  if (gain <= 0.004) return (_) => 0;
  final full = math.min(1.0, math.pow(gain / 1.4, 0.6).toDouble());
  return (share) {
    final at = share.clamp(0.0, 1.0) * (smooth.length - 1);
    final i = at.floor();
    final next = math.min(i + 1, smooth.length - 1);
    final value = smooth[i] + (smooth[next] - smooth[i]) * (at - i);
    return full * math.max(0, value - 1) / gain;
  };
}
