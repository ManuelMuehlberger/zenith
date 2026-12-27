import 'calendar.dart';
import 'exercise.dart';
import 'insights.dart';
import 'muscle.dart';

// The growth rings of the last 7 days, rule ST12. Pure functions, no clock and
// no store.

/// The dot of a muscle in the rings. A great jump goes before a new best.
enum RingDot { notTrained, trained, newBest, greatJump }

/// One muscle in the rings. Every number is a share of its average of the last
/// 8 weeks, so 1 is the white line.
class RingMuscle {
  const RingMuscle({
    required this.muscle,
    required this.dot,
    required this.now,
    required this.past,
  });
  final Muscle muscle;
  final RingDot dot;

  /// The last 7 days, 1 where it was not trained or has nothing before.
  final double now;

  /// One share for each earlier ring, oldest first, as many for every muscle.
  final List<double> past;

  bool get trained => dot != RingDot.notTrained;
}

/// One exercise that was done in the last 7 days.
class RingExercise {
  const RingExercise({
    required this.exercise,
    required this.toKg,
    this.fromKg,
    this.withBody = false,
  });
  final ExerciseInfo exercise;

  /// The best estimate of the last 7 days.
  final double toKg;

  /// The average of the last 8 weeks. Null without anything before.
  final double? fromKg;

  /// Whether the body weight is part of the kg.
  final bool withBody;

  /// Null without anything before.
  double? get gainPercent => fromKg == null ? null : (toKg / fromKg! - 1) * 100;
}

class StrengthRings {
  const StrengthRings({
    required this.muscles,
    required this.exercises,
    required this.isFirst,
  });

  /// All of them, in the order of [Muscle.values].
  final List<RingMuscle> muscles;

  /// Largest gain first, those without anything before last.
  final List<RingExercise> exercises;

  /// Nothing was done with weight before the last 7 days.
  final bool isFirst;

  /// The average gain of the exercises done, of all or of [muscle]. Null when
  /// none of them can be compared.
  double? gainPercent([Muscle? muscle]) {
    final gains = [
      for (final e in exercises)
        if (muscle == null || e.exercise.main == muscle) ?e.gainPercent,
    ];
    return gains.isEmpty ? null : gains.reduce((a, b) => a + b) / gains.length;
  }
}

/// The rings from the strength of all exercises, the new bests and the moments
/// that may be gold.
StrengthRings strengthRings(
  StrengthReport report, {
  required DateTime today,
  required Iterable<NewBest> newBests,
  required Iterable<GoldMoment> gold,
}) {
  final week = [
    for (final e in report.exercises)
      if (e.points.any((point) => daysBetween(point.date, today) < 7)) e,
  ];
  return StrengthRings(
    isFirst: week.length == report.exercises.length,
    muscles: [
      for (final muscle in Muscle.values)
        RingMuscle(
          muscle: muscle,
          dot: week.any((e) => e.exercise.main == muscle)
              ? RingDot.trained
              : RingDot.notTrained,
          now: 1,
          past: const [],
        ),
    ],
    exercises: [
      for (final e in week) RingExercise(exercise: e.exercise, toKg: e.toKg),
    ],
  );
}
