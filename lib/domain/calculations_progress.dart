import 'dart:math';

import 'calculations_records.dart';
import 'calculations_strength.dart';
import 'calendar.dart';
import 'cover_spec.dart';
import 'exercise.dart';
import 'history.dart';
import 'insights.dart';
import 'plan.dart';
import 'profile.dart';

// Comparing the times of one workout. Pure functions, no clock and no store.

/// Every time the plan [planId] was done up to [today], whatever was in it
/// then. [plan] is the plan as it is now, null when it was deleted. Null when
/// it was never done.
WorkoutProgress? progressOfWorkout(
  List<PastWorkout> history,
  String planId, {
  required DateTime today,
  WorkoutPlan? plan,
  WeightUnit unit = WeightUnit.kg,
}) {
  final times = oldestFirst(
    history.where(
      (workout) =>
          workout.planId == planId &&
          daysBetween(workout.startedAt, today) >= 0,
    ),
  );
  if (times.isEmpty) return null;
  final infos = {
    for (final time in times)
      for (final done in time.exercises)
        if (done.sets.isNotEmpty) done.exercise.id: done.exercise,
  };
  return WorkoutProgress(
    planId: planId,
    name: plan?.name ?? times.last.name,
    cover: plan?.cover ?? times.last.cover,
    times: List.unmodifiable(times),
    exercises: Map.unmodifiable({
      for (final MapEntry(key: id, value: info) in infos.entries)
        id: _progress(info, times, unit),
    }),
  );
}

ExerciseProgress _progress(
  ExerciseInfo info,
  List<PastWorkout> times,
  WeightUnit unit,
) {
  final days = [for (final time in times) setsOf(time, info.id)];
  final measure = days.any((sets) => sets.any((set) => set.kg > 0))
      ? ProgressMeasure.weight
      : info.kind == ExerciseKind.cardio
      ? ProgressMeasure.time
      : ProgressMeasure.reps;
  final entries = <ProgressEntry?>[];
  var before = const <SetEntry>[];
  double? previous;
  for (final (index, sets) in days.indexed) {
    if (sets.isEmpty) {
      entries.add(null);
      continue;
    }
    final best = sets.reduce((a, b) => isBetterSet(b, a) ? b : a);
    final value = _valueOf(measure, sets, best);
    entries.add(
      ProgressEntry(
        sets: List.unmodifiable(sets),
        best: best,
        value: value,
        change: exerciseChange(
          PastExercise(
            id: '${times[index].id}-${info.id}',
            exercise: info,
            sets: sets,
          ),
          before,
          unit,
        ),
        // The rounding makes equal what only differs in the last digits.
        weaker: previous != null && previous - value > 1e-6,
      ),
    );
    before = sets;
    previous = value;
  }
  return ExerciseProgress(
    exercise: info,
    measure: measure,
    entries: List.unmodifiable(entries),
  );
}

double _valueOf(ProgressMeasure measure, List<SetEntry> sets, SetEntry best) =>
    switch (measure) {
      ProgressMeasure.weight => oneRepMax(best),
      ProgressMeasure.reps =>
        sets.map((set) => set.reps).reduce(max).toDouble(),
      ProgressMeasure.time =>
        sets.fold<int>(0, (sum, set) => sum + set.seconds).toDouble(),
    };
