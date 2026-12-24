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
/// main muscle full and helping muscles half. Without any weight in the whole
/// history each workout counts as one.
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
    final amount = kg > 0 ? workout.kg : 1.0;
    for (final (layer, share) in workout.shares.indexed) {
      running[layer] += amount * share;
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
    final own = List.filled(MountainLayer.values.length, 0.0);
    for (final done in workout.exercises) {
      if (done.exercise.kind == ExerciseKind.cardio) continue;
      sets += done.sets.length;
      for (final SetEntry set in done.sets) {
        kg += set.reps * set.kg;
      }
      for (final layer in MountainLayer.values) {
        for (final muscle in layer.muscles) {
          own[layer.index] +=
              done.sets.length * muscleShare(done.exercise, muscle);
        }
      }
    }
    final total = own.fold(0.0, (sum, share) => sum + share);
    // An exercise without a muscle counts as core, as on a cover.
    shares = total > 0
        ? [for (final share in own) share / total]
        : [for (final layer in MountainLayer.values) _isCore(layer)];
  }

  static double _isCore(MountainLayer layer) =>
      layer == MountainLayer.arms ? 1 : 0;

  final DateTime start;
  int sets = 0;
  double kg = 0;
  late final List<double> shares;
}
