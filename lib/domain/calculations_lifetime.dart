import 'calculations_volume.dart';
import 'calendar.dart';
import 'exercise.dart';
import 'history.dart';
import 'insights.dart';
import 'periods.dart';
import 'plan.dart';

// Pure functions, no clock and no store.

/// Everything since the first workout up to [today]: the periods of the sun and
/// the height of the mountain.
///
/// The weight of a workout is divided between the layers like its sets, the
/// main muscle full and helping muscles half. An exercise without a muscle
/// counts as core, with its own weight. Without any weight in the whole history
/// each workout counts as one, divided like its sets.
LifetimeReport lifetimeReport(
  List<PastWorkout> history, {
  required DateTime today,
}) {
  final done = [
    for (final workout in history)
      if (daysBetween(workout.startedAt, today) >= 0) _Workout(workout),
  ]..sort((a, b) => a.start.compareTo(b.start));
  if (done.isEmpty) {
    return const LifetimeReport(periods: [], points: [], workouts: 0, kg: 0);
  }
  final first = done.first.start;
  final periods = periodsOf(first, today);
  final kg = done.fold(0.0, (sum, workout) => sum + workout.kg);
  final running = List.filled(MountainLayer.values.length, 0.0);
  final points = <MountainPoint>[];
  for (final workout in done) {
    for (final (layer, amount) in workout.layers(weighted: kg > 0).indexed) {
      running[layer] += amount;
    }
    var below = 0.0;
    points.add(
      MountainPoint(
        day: workout.start,
        totals: List.unmodifiable([for (final own in running) below += own]),
      ),
    );
  }
  var next = 0;
  return LifetimeReport(
    unit: periods.first.unit,
    first: DateTime(first.year, first.month, first.day),
    workouts: done.length,
    kg: kg,
    points: List.unmodifiable(points),
    periods: List.unmodifiable([
      for (final period in periods)
        () {
          final from = next;
          while (next < done.length &&
              daysBetween(done[next].start, period.to) >= 0) {
            next++;
          }
          return _period(period, done.sublist(from, next), first);
        }(),
    ]),
  );
}

LifetimePeriod _period(Period period, List<_Workout> done, DateTime first) {
  // Which workouts share a piece of the ring.
  Object piece(int index) => switch (period.unit) {
    PeriodUnit.month => index,
    PeriodUnit.quarter => daysBetween(first, done[index].start) ~/ 7,
    PeriodUnit.year => done[index].start.month,
  };
  final pieces = <Object, SunPiece>{};
  for (final (index, workout) in done.indexed) {
    pieces.update(
      piece(index),
      (known) => SunPiece(day: known.day, sets: known.sets + workout.sets),
      ifAbsent: () => SunPiece(day: workout.start, sets: workout.sets),
    );
  }
  return LifetimePeriod(
    from: period.from,
    to: period.to,
    workouts: done.length,
    sets: done.fold(0, (sum, workout) => sum + workout.sets),
    kg: done.fold(0.0, (sum, workout) => sum + workout.kg),
    pieces: List.unmodifiable(pieces.values),
  );
}

/// What one workout adds. Cardio has no sets here and no weight.
class _Workout {
  _Workout(PastWorkout workout) : start = workout.startedAt {
    for (final done in workout.exercises) {
      if (done.exercise.kind == ExerciseKind.cardio) continue;
      final counted = countedSets(done.sets);
      sets += counted.length;
      var own = 0.0;
      for (final set in counted) {
        own += set.reps * set.kg;
      }
      kg += own;
      final shares = [
        for (final layer in MountainLayer.values)
          layer.muscles.fold(
            0.0,
            (sum, muscle) => sum + muscleShare(done.exercise, muscle),
          ),
      ];
      if (shares.every((share) => share == 0)) {
        // An exercise without a muscle counts as core, as on a cover.
        _looseSets += counted.length;
        _looseKg += own;
        continue;
      }
      for (final (layer, share) in shares.indexed) {
        _muscled[layer] += counted.length * share;
      }
    }
  }

  final DateTime start;
  int sets = 0;
  double kg = 0;

  /// The sets of the exercises with a muscle, by layer, and of those without.
  final _muscled = List.filled(MountainLayer.values.length, 0.0);
  int _looseSets = 0;
  double _looseKg = 0;

  /// What each layer gets: of the weight, or of the one workout it is.
  List<double> layers({required bool weighted}) {
    final total = _muscled.fold(0.0, (sum, share) => sum + share);
    // Shares of a muscle add up to the sets of its exercises.
    final all = total + _looseSets;
    final (amount, loose) = weighted
        ? (kg - _looseKg, _looseKg)
        : all == 0
        ? (0.0, 1.0)
        : (total / all, _looseSets / all);
    return [
      for (final layer in MountainLayer.values)
        (total > 0 ? amount * _muscled[layer.index] / total : 0) +
            (layer == MountainLayer.arms
                ? loose + (total > 0 ? 0 : amount)
                : 0),
    ];
  }
}
