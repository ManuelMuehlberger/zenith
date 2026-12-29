import 'calendar.dart';
import 'history.dart';
import 'insights.dart';

/// The kg lifted in each part of the timeframe, oldest first: each workout of
/// the last 7 days, each of the 4 weeks, each sixth of the six months. Parts
/// without weight are left out, so they add up to all that was lifted.
///
/// [workouts] are those of the timeframe, oldest first. "All" has no parts.
/// With [kgOf] only that weight of each workout counts.
// policy: allow-public-api the parts of the card "Weight lifted".
List<double> weightLiftedParts(
  List<PastWorkout> workouts, {
  required DateTime today,
  required Timeframe frame,
  double Function(PastWorkout workout)? kgOf,
}) {
  final span = daysBack(frame);
  final count = switch (frame) {
    Timeframe.days7 => workouts.length,
    Timeframe.weeks4 => 4,
    Timeframe.months6 => 6,
    Timeframe.all => 0,
  };
  if (count == 0) return const [];
  final parts = List<double>.filled(count, 0);
  for (final (index, workout) in workouts.indexed) {
    var at = index;
    if (frame != Timeframe.days7) {
      final age = daysBetween(workout.startedAt, today).clamp(0, span - 1);
      at = count - 1 - age * count ~/ span;
    }
    parts[at] += kgOf?.call(workout) ?? workout.totalKg;
  }
  return [
    for (final kg in parts)
      if (kg > 0) kg,
  ];
}
