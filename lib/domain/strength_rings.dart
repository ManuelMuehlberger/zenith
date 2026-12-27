import 'dart:math';

import 'calculations_records.dart';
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

// The days of the week, of each block, and of the 8 weeks before the week.
const _weekDays = 7;
const _usualBlocks = 8;
const _usualEnd = _weekDays * (_usualBlocks + 1);

// The earlier rings.
const _ringDays = 28;
const _mostRings = 6;

/// The rings from the strength of all exercises, the new bests and the moments
/// that may be gold. [trained] are the main muscles of the last 7 days, also of
/// exercises without weight.
StrengthRings strengthRings(
  StrengthReport report, {
  required DateTime today,
  required Iterable<NewBest> newBests,
  required Iterable<GoldMoment> gold,
  Iterable<Muscle> trained = const [],
}) {
  final lifts = [for (final e in report.exercises) _Lift(e, today)];
  final week = [
    for (final lift in lifts)
      if (lift.week != null) lift,
  ];
  final ages = _ringAges(lifts.fold(0, (most, l) => max(most, l.oldest)));
  final dots = {
    for (final muscle in trained) muscle: RingDot.trained,
    ..._dots(week, today, newBests, gold),
  };
  return StrengthRings(
    isFirst: week.isNotEmpty && lifts.every((lift) => lift.oldest < _weekDays),
    muscles: _muscles(lifts, ages, dots),
    exercises: List.unmodifiable(
      stableSorted<RingExercise>([
        for (final lift in week)
          RingExercise(
            exercise: lift.strength.exercise,
            toKg: lift.week!,
            fromKg: lift.usual,
            withBody: lift.strength.withBody,
          ),
      ], _largestGainFirst),
    ),
  );
}

/// The estimates of one exercise, by how many days ago they were.
class _Lift {
  _Lift(this.strength, DateTime today)
    : values = [
        for (final point in strength.points)
          (
            age: daysBetween(point.date, today),
            kg: strength.firstKg * (1 + point.percent / 100),
          ),
      ];
  final ExerciseStrength strength;

  /// Oldest first.
  final List<({int age, double kg})> values;

  int get oldest => values.first.age;

  /// The best of the last 7 days, null when it was not done in them.
  late final double? week = _best(0);

  /// The average best of those of the 8 weeks before in which it was done, else
  /// the last one before them. Null when it was never done before the week.
  late final double? usual = _usual();

  /// The value it had [age] days ago, before its first one that one.
  double at(int age) => values
      .lastWhere((value) => value.age >= age, orElse: () => values.first)
      .kg;

  double? _best(int block) {
    double? best;
    for (final (:age, :kg) in values) {
      if (age >= 0 && age ~/ _weekDays == block) best = max(best ?? kg, kg);
    }
    return best;
  }

  double? _usual() {
    final bests = [
      for (var block = 1; block <= _usualBlocks; block++) ?_best(block),
    ];
    if (bests.isNotEmpty) return _mean(bests);
    return values.where((value) => value.age >= _usualEnd).lastOrNull?.kg;
  }
}

double _mean(Iterable<double> values) =>
    values.reduce((a, b) => a + b) / values.length;

/// How many days ago each earlier ring was, oldest first: one for each 4 full
/// weeks between the first workout, [oldest] days ago, and the 8 weeks.
List<int> _ringAges(int oldest) {
  final span = oldest - _usualEnd + 1;
  final rings = max(0, min(_mostRings, span ~/ _ringDays));
  return [
    for (var ring = 1; ring <= rings; ring++) oldest + 1 - span * ring ~/ rings,
  ];
}

/// The dot of each muscle that was trained in the week.
Map<Muscle, RingDot> _dots(
  List<_Lift> week,
  DateTime today,
  Iterable<NewBest> newBests,
  Iterable<GoldMoment> gold,
) {
  bool inWeek(DateTime day) {
    final age = daysBetween(day, today);
    return age >= 0 && age < _weekDays;
  }

  final best = {
    for (final other in newBests)
      if (inWeek(other.date)) other.exercise.id,
  };
  final jumps = [
    for (final moment in gold)
      if (moment.kind == GoldKind.greatJump && inWeek(moment.day)) moment,
  ]..sort((a, b) => a.day.compareTo(b.day));
  final jump = jumps.lastOrNull?.exercise?.id;
  final dots = <Muscle, RingDot>{};
  for (final lift in week) {
    final ExerciseInfo(:id, :main) = lift.strength.exercise;
    if (main == null) continue;
    final dot = id == jump
        ? RingDot.greatJump
        : best.contains(id)
        ? RingDot.newBest
        : RingDot.trained;
    // The values of [RingDot] go from the least to the most.
    if (dot.index > (dots[main]?.index ?? 0)) dots[main] = dot;
  }
  return dots;
}

List<RingMuscle> _muscles(
  List<_Lift> lifts,
  List<int> ages,
  Map<Muscle, RingDot> dots,
) {
  final known = <Muscle, List<_Lift>>{};
  for (final lift in lifts) {
    final main = lift.strength.exercise.main;
    if (main != null && lift.usual != null) (known[main] ??= []).add(lift);
  }
  final pasts = {
    for (final MapEntry(key: muscle, value: own) in known.entries)
      muscle: [
        for (final age in ages)
          _mean([for (final lift in own) lift.at(age) / lift.usual!]),
      ],
  };
  // A muscle without data goes with the others, so that it bends no ring.
  final others = [
    for (var ring = 0; ring < ages.length; ring++)
      pasts.isEmpty
          ? 1.0
          : _mean([for (final past in pasts.values) past[ring]]),
  ];
  double now(Muscle muscle) {
    final done = [
      for (final lift in known[muscle] ?? const <_Lift>[])
        if (lift.week case final week?) week / lift.usual!,
    ];
    return done.isEmpty ? 1 : _mean(done);
  }

  return List.unmodifiable([
    for (final muscle in Muscle.values)
      RingMuscle(
        muscle: muscle,
        dot: dots[muscle] ?? RingDot.notTrained,
        now: now(muscle),
        past: List.unmodifiable(pasts[muscle] ?? others),
      ),
  ]);
}

/// Those without a gain come last. The rounding makes gains equal that only
/// differ in the last digits.
int _largestGainFirst(RingExercise a, RingExercise b) {
  double rank(RingExercise e) =>
      ((e.gainPercent ?? double.negativeInfinity) * 1e6).roundToDouble();
  return rank(b).compareTo(rank(a));
}
