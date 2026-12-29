import 'dart:math';

import 'calendar.dart';
import 'exercise.dart';
import 'history.dart';
import 'insights.dart';
import 'periods.dart';
import 'plan.dart';
import 'weight_lifted.dart';

// Pure functions, no clock and no store.

/// One exercise and the kg lifted with it. It counts only for the [layer] of
/// its main muscle, one without a muscle for the arms and core.
class LiftedExercise {
  LiftedExercise(this.exercise, this.kg);
  final ExerciseInfo exercise;
  final double kg;

  MountainLayer get layer => layerOf(exercise);
}

/// The layer an exercise belongs to.
MountainLayer layerOf(ExerciseInfo exercise) => MountainLayer.values.firstWhere(
  (layer) => layer.muscles.contains(exercise.main),
  orElse: () => MountainLayer.arms,
);

/// One month, quarter or year of the longer timeframes.
class LiftedPeriod {
  const LiftedPeriod(this.period, {required this.days, required this.kg});
  final Period period;

  /// Of its workouts with weight.
  final List<DateTime> days;
  final double kg;
}

/// What the page "Weight lifted" shows of one timeframe.
class LiftedReport {
  LiftedReport({
    required this.frame,
    required this.from,
    required this.today,
    required this.workouts,
    required this.exercises,
    required this.periods,
    required this.trend,
    required this.change,
  });

  final Timeframe frame;

  /// The first day: of the timeframe, or of the first workout where that was
  /// later.
  final DateTime from;
  final DateTime today;

  /// Those of the timeframe with weight, oldest first.
  final List<PastWorkout> workouts;

  /// The most weight first.
  final List<LiftedExercise> exercises;

  /// Empty on 7 days and 4 weeks.
  final List<LiftedPeriod> periods;

  /// For each layer, from the bottom, the kg a week from [from] to [today] in
  /// even steps. Empty on 7 days and 4 weeks.
  final List<List<double>> trend;

  /// How much more was lifted in the last 4 weeks than in the first 4, in
  /// percent. Null where there is nothing to compare.
  final int? change;

  bool get long => isLong(frame);

  double get kg => exercises.fold(0, (sum, one) => sum + one.kg);

  double layerKg(MountainLayer layer) => exercises
      .where((one) => one.layer == layer)
      .fold(0, (sum, one) => sum + one.kg);

  /// The kg of each workout, week or month, only of what [counts].
  List<double> parts([bool Function(ExerciseInfo exercise)? counts]) =>
      weightLiftedParts(
        workouts,
        today: today,
        frame: frame == Timeframe.all ? Timeframe.months6 : frame,
        kgOf: (workout) => _kg(workout, counts ?? (_) => true),
      );
}

/// Whether [frame] shows how it went over time, not how it splits up.
bool isLong(Timeframe frame) =>
    frame == Timeframe.months6 || frame == Timeframe.all;

double _kgOf(PastExercise done) =>
    countedSets(done.sets).fold(0, (sum, set) => sum + set.reps * set.kg);

double _kg(PastWorkout workout, bool Function(ExerciseInfo exercise) counts) =>
    workout.exercises
        .where((done) => counts(done.exercise))
        .fold(0, (sum, done) => sum + _kgOf(done));

/// The report of [frame] from the whole [history], in any order.
LiftedReport liftedReport(
  List<PastWorkout> history, {
  required DateTime today,
  required Timeframe frame,
}) {
  final day = DateTime(today.year, today.month, today.day);
  final lifted = [
    for (final workout in history)
      if (workout.totalKg > 0 && daysBetween(workout.startedAt, day) >= 0)
        workout,
  ]..sort((a, b) => a.startedAt.compareTo(b.startedAt));
  final opens = frame == Timeframe.all
      ? null
      : daysBefore(day, daysBack(frame) - 1);
  final first = lifted.firstOrNull?.startedAt ?? day;
  final from = opens != null && opens.isAfter(first)
      ? opens
      : DateTime(first.year, first.month, first.day);
  final workouts = [
    for (final workout in lifted)
      if (daysBetween(from, workout.startedAt) >= 0) workout,
  ];
  final long = isLong(frame) && workouts.isNotEmpty;
  return LiftedReport(
    frame: frame,
    from: from,
    today: day,
    workouts: workouts,
    exercises: _exercises(workouts),
    periods: long ? _periods(workouts, from, day) : const [],
    trend: long ? _trend(workouts, from, day) : const [],
    change: long ? _change(workouts, from, day) : null,
  );
}

List<LiftedExercise> _exercises(List<PastWorkout> workouts) {
  final kg = <String, double>{};
  final known = <String, ExerciseInfo>{};
  for (final done in workouts.expand((workout) => workout.exercises)) {
    final own = _kgOf(done);
    if (own == 0) continue;
    known[done.exercise.id] = done.exercise;
    kg.update(done.exercise.id, (sum) => sum + own, ifAbsent: () => own);
  }
  return [
    for (final MapEntry(:key, :value) in kg.entries)
      LiftedExercise(known[key]!, value),
  ]..sort((a, b) {
    final by = b.kg.compareTo(a.kg);
    return by != 0 ? by : a.exercise.name.compareTo(b.exercise.name);
  });
}

List<LiftedPeriod> _periods(
  List<PastWorkout> workouts,
  DateTime from,
  DateTime today,
) => [
  for (final period in periodsOf(from, today))
    () {
      final own = workouts.where(
        (workout) =>
            daysBetween(period.from, workout.startedAt) >= 0 &&
            daysBetween(workout.startedAt, period.to) >= 0,
      );
      return LiftedPeriod(
        period,
        days: [for (final workout in own) workout.startedAt],
        kg: own.fold(0, (sum, workout) => sum + workout.totalKg),
      );
    }(),
];

/// The steps of the trend from the first day to the last.
const trendSteps = 72;

/// A soft average over time, so that the hill shows where it goes and not each
/// week without a workout. It reaches further the longer the history is.
List<List<double>> _trend(
  List<PastWorkout> workouts,
  DateTime from,
  DateTime today,
) {
  final span = max(1, daysBetween(from, today));
  final soft = max(3.0, span * 0.07);
  double near(double days) => exp(-days * days / (2 * soft * soft));
  final lifted = [
    for (final workout in workouts)
      (
        day: daysBetween(from, workout.startedAt),
        layers: [
          for (final layer in MountainLayer.values)
            _kg(workout, (exercise) => layerOf(exercise) == layer),
        ],
      ),
  ];
  final trend = [
    for (final _ in MountainLayer.values) List.filled(trendSteps, 0.0),
  ];
  for (var step = 0; step < trendSteps; step++) {
    final at = span * step / (trendSteps - 1);
    // Beyond both ends there are no days that could have had weight.
    var days = 0.0;
    for (var day = 0; day <= span; day++) {
      days += near(day - at);
    }
    for (final workout in lifted) {
      final share = near(workout.day - at) / days * 7;
      for (final (layer, kg) in workout.layers.indexed) {
        trend[layer][step] += kg * share;
      }
    }
  }
  return trend;
}

int? _change(List<PastWorkout> workouts, DateTime from, DateTime today) {
  const weeks = 28;
  if (daysBetween(from, today) + 1 < weeks * 3) return null;
  var before = 0.0;
  var now = 0.0;
  for (final workout in workouts) {
    if (daysBetween(from, workout.startedAt) < weeks) before += workout.totalKg;
    if (daysBetween(workout.startedAt, today) < weeks) now += workout.totalKg;
  }
  return before == 0 || now == 0 ? null : ((now / before - 1) * 100).round();
}
