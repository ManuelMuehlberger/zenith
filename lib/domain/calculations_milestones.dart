import 'dart:math';

import 'calendar.dart';
import 'exercise.dart';
import 'history.dart';
import 'insights.dart';
import 'set_kind.dart';

// The milestones of the achievements. Pure functions, no clock and no store.
// [past] is always oldest first and reaches up to today.

/// How old a body weight may be to count, in days.
const _bodyWeightDays = 14;

const _liftedTonnes = [10, 50, 100, 250, 500, 1000];
const _liftedStepTonnes = 1000;

/// Sums of kg are not exact.
const _rounding = 1e-6;

/// [first], then every [step] without end.
Iterable<int> targetsFrom(List<int> first, int step) sync* {
  yield* first;
  for (var target = first.last + step; ; target += step) {
    yield target;
  }
}

/// All reached targets and the next open one. [targets] rise without end.
List<Milestone> milestonesOf(
  Iterable<int> targets,
  int current,
  DateTime? Function(int target) reachedOn,
) {
  final milestones = <Milestone>[];
  for (final target in targets) {
    final date = reachedOn(target);
    milestones.add(
      Milestone(target: target, current: current, reachedOn: date),
    );
    if (date == null) break;
  }
  return List.unmodifiable(milestones);
}

/// The place of a target of [kg] among all of weight lifted, from 0.
int liftedStep(int kg) {
  final tonnes = kg ~/ 1000;
  final step = _liftedTonnes.indexOf(tonnes);
  return step >= 0
      ? step
      : _liftedTonnes.length + tonnes ~/ _liftedStepTonnes - 2;
}

/// All weight lifted, with targets and current amount in kg.
List<Milestone> weightLiftedMilestones(List<PastWorkout> past) {
  final targets = targetsFrom([
    for (final tonnes in _liftedTonnes) tonnes * 1000,
  ], _liftedStepTonnes * 1000).iterator..moveNext();
  final reachedOn = <int, DateTime>{};
  var kg = 0.0;
  for (final workout in past) {
    kg += workout.totalKg;
    while (kg + _rounding >= targets.current) {
      reachedOn[targets.current] = workout.startedAt;
      targets.moveNext();
    }
  }
  return milestonesOf(
    targetsFrom([
      for (final tonnes in _liftedTonnes) tonnes * 1000,
    ], _liftedStepTonnes * 1000),
    (kg + _rounding).floor(),
    (target) => reachedOn[target],
  );
}

/// The heaviest free weight of a day or of all time.
typedef _Lift = ({DateTime date, double kg, ExerciseInfo exercise});

/// Free weights in quarters of the body weight, from 0.5 up. Of several
/// quarters first reached on one day only the highest is listed.
List<BodyWeightMilestone> bodyWeightMilestones(
  List<PastWorkout> past,
  List<BodyWeightEntry> bodyWeights, {
  required DateTime today,
}) {
  final weights = [...bodyWeights]..sort((a, b) => a.date.compareTo(b.date));
  final milestones = <BodyWeightMilestone>[];
  _Lift? heaviest;
  var quarters = 1;
  var next = 0;
  for (final lift in _liftsByDay(past)) {
    if (heaviest == null || lift.kg > heaviest.kg) heaviest = lift;
    while (next < weights.length &&
        daysBetween(weights[next].date, lift.date) >= 0) {
      next++;
    }
    final body = _current(next == 0 ? null : weights[next - 1], lift.date);
    if (body == null) continue;
    final reached = (lift.kg * 4 / body + _rounding).floor();
    if (reached <= quarters) continue;
    quarters = reached;
    milestones.add(
      BodyWeightMilestone(
        factor: quarters / 4,
        reachedOn: lift.date,
        exercise: lift.exercise,
        kg: lift.kg,
      ),
    );
  }
  final latest = weights
      .where((entry) => daysBetween(entry.date, today) >= 0)
      .lastOrNull;
  final body = _current(latest, today);
  // Weights from days without a body weight reached nothing, but the next step
  // still lies above them.
  final lifted = body == null || heaviest == null
      ? 0
      : (heaviest.kg * 4 / body + _rounding).floor();
  final factor = (max(quarters, lifted) + 1) / 4;
  milestones.add(
    BodyWeightMilestone(
      factor: factor,
      exercise: heaviest?.exercise,
      kg: heaviest?.kg,
      neededKg: body == null ? null : body * factor,
      needsBodyWeight: body == null,
    ),
  );
  return List.unmodifiable(milestones);
}

/// The kg of [entry] if it still counts on [day].
double? _current(BodyWeightEntry? entry, DateTime day) =>
    entry == null ||
        entry.kg <= 0 ||
        daysBetween(entry.date, day) > _bodyWeightDays
    ? null
    : entry.kg;

/// For each day with a free weight its heaviest set, oldest first.
Iterable<_Lift> _liftsByDay(List<PastWorkout> past) {
  final days = <DateTime, _Lift>{};
  for (final workout in past) {
    final start = workout.startedAt;
    final day = DateTime(start.year, start.month, start.day);
    for (final done in workout.exercises) {
      if (!_isFreeWeight(done.exercise)) continue;
      for (final set in measuredSets(done.sets)) {
        if (set.reps < 1 || set.kg <= (days[day]?.kg ?? 0)) continue;
        days[day] = (date: start, kg: set.kg, exercise: done.exercise);
      }
    }
  }
  return days.values;
}

bool _isFreeWeight(ExerciseInfo exercise) =>
    exercise.equipment == Equipment.barbell ||
    exercise.equipment == Equipment.dumbbell;
