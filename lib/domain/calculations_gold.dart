import 'dart:math';

import 'calculations_records.dart';
import 'calendar.dart';
import 'exercise.dart';
import 'history.dart';
import 'insights.dart';
import 'plan.dart';

// The moments that may be gold, rule CO7. Pure functions, no clock and no
// store.

const _every = 50;

// The great jump, in days, shares and counts.
const _recentDays = 42;
const _windowDays = 84;
const _usualDays = 182;
const _restDays = 56;
const _gapDays = 21;
const _bodyWeightDays = 28;
const _minRecent = 4;
const _minWindow = 6;
const _minComparisons = 8;
const _minGain = 0.06;
const _timesUsual = 2;
const _bodyShare = 0.05;

/// For the share of the body weight when there is none.
const _assumedBodyKg = 75.0;

/// Every moment up to [today], oldest first.
List<GoldMoment> goldMoments(
  List<PastWorkout> history, {
  required List<BodyWeightEntry> bodyWeights,
  required DateTime today,
}) {
  final past = oldestFirst(
    history.where((workout) => daysBetween(workout.startedAt, today) >= 0),
  );
  return List.unmodifiable(
    stableSorted<GoldMoment>([
      ..._counted(past),
      ..._years(past, today),
      ..._greatJumps(past, bodyWeights),
    ], (a, b) => a.day.compareTo(b.day)),
  );
}

/// Those of [moments] that [workout] has: its own, and a year on its day.
List<GoldMoment> goldMomentsOf(List<GoldMoment> moments, PastWorkout workout) =>
    [
      for (final moment in moments)
        if (moment.kind == GoldKind.years
            ? daysBetween(moment.day, workout.startedAt) == 0
            : moment.workoutId == workout.id)
          moment,
    ];

/// The great jump of [workout] as if it was saved after [history], with the set
/// that made it: the heaviest of its exercise, as indexes into the workout.
({GoldMoment moment, int exercise, int set})? greatJumpOf(
  List<PastWorkout> history,
  PastWorkout workout, {
  required List<BodyWeightEntry> bodyWeights,
  required DateTime today,
}) {
  final moments = goldMoments(
    [...history, workout],
    bodyWeights: bodyWeights,
    today: today,
  );
  final moment = goldMomentsOf(
    moments,
    workout,
  ).where((m) => m.kind == GoldKind.greatJump).firstOrNull;
  if (moment == null) return null;
  ({int exercise, int set})? top;
  var kg = 0.0;
  // The places are those of the cover: sets that count, and exercises with any.
  final shown = [
    for (final done in workout.exercises)
      if (countedSets(done.sets) case final sets when sets.isNotEmpty)
        (id: done.exercise.id, sets: sets),
  ];
  for (final (e, done) in shown.indexed) {
    if (done.id != moment.exercise!.id) continue;
    for (final (s, set) in done.sets.indexed) {
      if (!set.kind.isMeasured || set.kg <= kg) continue;
      kg = set.kg;
      top = (exercise: e, set: s);
    }
  }
  return top == null
      ? null
      : (moment: moment, exercise: top.exercise, set: top.set);
}

DateTime _dayOf(DateTime time) => DateTime(time.year, time.month, time.day);

/// Every 50th workout and every 50th time of the same plan.
Iterable<GoldMoment> _counted(List<PastWorkout> past) sync* {
  final times = <String, int>{};
  for (final (index, workout) in past.indexed) {
    GoldMoment moment(GoldKind kind, int number) => GoldMoment(
      kind: kind,
      day: _dayOf(workout.startedAt),
      number: number,
      workoutId: workout.id,
      planId: workout.planId,
    );
    if ((index + 1) % _every == 0) yield moment(GoldKind.workouts, index + 1);
    final plan = workout.planId;
    if (plan == null) continue;
    final time = times.update(plan, (n) => n + 1, ifAbsent: () => 1);
    if (time % _every == 0) yield moment(GoldKind.planTimes, time);
  }
}

/// Each full year since the first workout. 29 February is 28 February in
/// other years.
Iterable<GoldMoment> _years(List<PastWorkout> past, DateTime today) sync* {
  if (past.isEmpty) return;
  final first = past.first.startedAt;
  for (var years = 1; ; years++) {
    final year = first.year + years;
    // Day 0 of March is the last day of February.
    final last = DateTime(year, first.month + 1, 0).day;
    final day = DateTime(year, first.month, min(first.day, last));
    if (daysBetween(day, today) < 0) return;
    yield GoldMoment(kind: GoldKind.years, day: day, number: years);
  }
}

/// One exercise on one day.
class _Day {
  _Day(this.date, this.workoutId, this.exercise)
    : number = daysBetween(DateTime(2000), date);
  final DateTime date;
  final int number;
  final ExerciseInfo exercise;

  /// Of the workout with the heaviest weight.
  String workoutId;
  double estimate = 0;
  double heaviest = 0;
}

typedef _Jump = ({_Day day, double gain});

/// Unlike ST1 a single rep is the weight itself and reps count up to 12, as in
/// the tested rule.
double _estimate(SetEntry set) =>
    set.reps > 1 ? set.kg * (1 + min(set.reps, 12) / 30) : set.kg;

/// The days of each exercise done with weight, oldest first.
Iterable<List<_Day>> _daysByExercise(List<PastWorkout> past) {
  final exercises = <String, Map<DateTime, _Day>>{};
  for (final workout in past) {
    final date = _dayOf(workout.startedAt);
    for (final done in workout.exercises) {
      if (done.exercise.weightHelps) continue;
      for (final set in measuredSets(done.sets)) {
        if (set.kg <= 0) continue;
        final day = exercises
            .putIfAbsent(done.exercise.id, () => {})
            .putIfAbsent(date, () => _Day(date, workout.id, done.exercise));
        day.estimate = max(day.estimate, _estimate(set));
        if (set.kg > day.heaviest) {
          day.heaviest = set.kg;
          day.workoutId = workout.id;
        }
      }
    }
  }
  return exercises.values.map((days) => days.values.toList());
}

/// The average body weight of the 28 days up to a day, null without one.
class _BodyWeights {
  _BodyWeights(List<BodyWeightEntry> entries)
    : _entries = [
        for (final entry in entries)
          (day: daysBetween(DateTime(2000), entry.date), kg: entry.kg),
      ]..sort((a, b) => a.day.compareTo(b.day));

  final List<({int day, double kg})> _entries;
  final Map<int, double?> _known = {};

  double? on(int day) => _known.putIfAbsent(day, () {
    var low = 0;
    var high = _entries.length;
    while (low < high) {
      final middle = (low + high) ~/ 2;
      if (_entries[middle].day < day - _bodyWeightDays) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    var sum = 0.0;
    var count = 0;
    for (var i = low; i < _entries.length && _entries[i].day <= day; i++) {
      sum += _entries[i].kg;
      count++;
    }
    return sum > 0 ? sum / count : null;
  });
}

/// The jumps of all exercises, at most one in 8 weeks, of one day the larger.
Iterable<GoldMoment> _greatJumps(
  List<PastWorkout> past,
  List<BodyWeightEntry> bodyWeights,
) sync* {
  final body = _BodyWeights(bodyWeights);
  final jumps = stableSorted<_Jump>(
    [for (final days in _daysByExercise(past)) ..._jumpsOf(days, body)],
    (a, b) {
      final order = a.day.number.compareTo(b.day.number);
      return order != 0 ? order : b.gain.compareTo(a.gain);
    },
  );
  int? last;
  for (final (:day, :gain) in jumps) {
    if (last != null && day.number - last < _restDays) continue;
    last = day.number;
    yield GoldMoment(
      kind: GoldKind.greatJump,
      day: day.date,
      workoutId: day.workoutId,
      exercise: day.exercise,
      gainPercent: gain * 100,
    );
  }
}

/// The jumps of one exercise, [days] oldest first.
List<_Jump> _jumpsOf(List<_Day> days, _BodyWeights body) {
  final jumps = <_Jump>[];
  // The gain of every earlier day that could be compared.
  final gains = <({int day, double gain})>[];
  var from = 0;
  var usualFrom = 0;
  var top = 0.0;
  for (final (index, day) in days.indexed) {
    while (days[from].number < day.number - _windowDays) {
      from++;
    }
    final gain = _gainOver(days, from, index, body);
    if (gain != null) {
      while (usualFrom < gains.length &&
          gains[usualFrom].day < day.number - _usualDays) {
        usualFrom++;
      }
      final usual = [for (final old in gains.skip(usualFrom)) old.gain];
      if (day.heaviest > top &&
          _isGreat(gain, usual, day.estimate, body.on(day.number))) {
        jumps.add((day: day, gain: gain));
      }
      gains.add((day: day.number, gain: gain));
    }
    top = max(top, day.heaviest);
  }
  return jumps;
}

/// How far the day [index] is above what is normal: the higher average of the
/// last 6 weeks and of the last 3 months, which start at [from]. Null without
/// enough days, or after a gap.
double? _gainOver(List<_Day> days, int from, int index, _BodyWeights body) {
  final day = days[index];
  final window = days.sublist(from, index);
  final recent = [
    for (final other in window)
      if (other.number >= day.number - _recentDays) other,
  ];
  if (recent.length < _minRecent || window.length < _minWindow) return null;
  for (var i = max(from, 1); i <= index; i++) {
    if (days[i].number - days[i - 1].number > _gapDays) return null;
  }
  final relative = [
    day,
    ...window,
  ].every((other) => body.on(other.number) != null);
  double value(_Day of) =>
      relative ? of.estimate / body.on(of.number)! : of.estimate;
  final normal = max(_mean(recent.map(value)), _mean(window.map(value)));
  return value(day) / normal - 1;
}

/// At least 6%, twice the usual gain and 5% of the body weight in kg.
bool _isGreat(
  double gain,
  List<double> usual,
  double estimate,
  double? bodyKg,
) =>
    usual.length >= _minComparisons &&
    gain >= max(_timesUsual * max(0, _mean(usual)), _minGain) &&
    gain * estimate / (1 + gain) >= _bodyShare * (bodyKg ?? _assumedBodyKg);

double _mean(Iterable<double> values) =>
    values.isEmpty ? 0 : values.reduce((a, b) => a + b) / values.length;
