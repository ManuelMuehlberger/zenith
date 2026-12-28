// Hand made growth rings, after the numbers of the chosen sketch.
import 'dart:math';

import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/domain/strength_rings.dart';

/// Name, muscle, kg in the first weeks, kg on average in the last 8 weeks, then
/// the last 7 days against that: a full week, one with a great jump, one
/// workout and after a break. 0 is not done.
const _lifts = [
  ('Bench press', Muscle.chest, 62.0, 92.0, [1.045, 1.045, 1.03, .92]),
  ('Incline dumbbell', Muscle.chest, 24.0, 37.0, [1.03, 1.03, 1.01, .95]),
  ('Overhead press', Muscle.shoulders, 38.0, 55.0, [.94, .94, 1.03, .9]),
  ('Lateral raise', Muscle.shoulders, 10.0, 15.0, [.97, .97, 1.05, 0]),
  ('Rope pushdown', Muscle.triceps, 25.0, 41.0, [1.02, 1.02, 1.04, .93]),
  ('Front squat', Muscle.quads, 60.0, 103.0, [.94, 1.12, 0, .87]),
  ('Leg press', Muscle.quads, 110.0, 200.0, [.98, 1.03, 0, .93]),
  ('Calf raise', Muscle.calves, 60.0, 100.0, [1.0, 1.0, 0, 0]),
  ('Romanian deadlift', Muscle.hamstrings, 70.0, 126.0, [1.06, 1.06, 0, .91]),
  ('Hip thrust', Muscle.glutes, 80.0, 150.0, [1.03, 1.03, 0, .94]),
  ('Barbell row', Muscle.back, 58.0, 87.0, [1.045, 1.02, 0, .96]),
  ('Lat pulldown', Muscle.back, 55.0, 84.0, [1.0, 1.0, 0, .97]),
  ('Hammer curl', Muscle.biceps, 14.0, 22.5, [1.03, 1.03, 0, .93]),
];

const _wobble = {
  Muscle.chest: .02,
  Muscle.shoulders: -.03,
  Muscle.triceps: .035,
  Muscle.forearms: .025,
  Muscle.core: -.02,
  Muscle.quads: .04,
  Muscle.calves: -.045,
  Muscle.hamstrings: .015,
  Muscle.glutes: -.03,
  Muscle.back: .03,
  Muscle.biceps: -.015,
};

/// Which of the weeks of the sketch.
enum RingWeek { full, jump, oneWorkout, afterBreak }

/// How far the six earlier rings had come to the average.
const _times = [0.0, .16, .32, .48, .64, .82];

RingExercise ringExercise(
  String name,
  Muscle muscle,
  double toKg, [
  double? fromKg,
]) => RingExercise(
  exercise: ExerciseInfo(
    id: name,
    name: name,
    kind: ExerciseKind.strength,
    equipment: Equipment.barbell,
    main: muscle,
  ),
  toKg: toKg,
  fromKg: fromKg,
);

/// Rings with what each muscle of [dots] has, all others empty.
StrengthRings ringsOf({
  Map<Muscle, RingDot> dots = const {},
  Map<Muscle, double> now = const {},
  Map<Muscle, List<double>> past = const {},
  List<RingExercise> exercises = const [],
  bool isFirst = false,
}) {
  final count = past.values.firstOrNull?.length ?? 0;
  return StrengthRings(
    isFirst: isFirst,
    exercises: exercises,
    muscles: [
      for (final muscle in Muscle.values)
        RingMuscle(
          muscle: muscle,
          dot: dots[muscle] ?? RingDot.notTrained,
          now: now[muscle] ?? 1,
          past: past[muscle] ?? List.filled(count, 1),
        ),
    ],
  );
}

double _mean(Iterable<double> values) =>
    values.reduce((a, b) => a + b) / values.length;

Map<Muscle, List<double>> _past() => {
  for (final muscle in Muscle.values)
    muscle: [
      for (final q in _times)
        _mean([
              for (final (_, main, first, usual, _) in _lifts)
                if (main == muscle)
                  (first + (usual - first) * (1 - pow(1 - q, 1.6))) / usual,
              // Nothing with weight is done for these two.
              if (muscle == Muscle.core || muscle == Muscle.forearms)
                .61 + .39 * q,
            ]) +
            _wobble[muscle]! * sin(q * pi * 2) * (1 - q),
    ],
};

/// One of the weeks of the sketch.
StrengthRings ringWeek(RingWeek week) {
  final done = [
    for (final (name, muscle, _, usual, shares) in _lifts)
      if (shares[week.index] > 0)
        ringExercise(name, muscle, usual * shares[week.index], usual),
  ]..sort((a, b) => b.gainPercent!.compareTo(a.gainPercent!));
  final dots = <Muscle, RingDot>{};
  final now = <Muscle, double>{};
  for (final muscle in Muscle.values) {
    final shares = [
      for (final e in done)
        if (e.exercise.main == muscle) e.toKg / e.fromKg!,
    ];
    if (shares.isEmpty) continue;
    now[muscle] = _mean(shares);
    dots[muscle] = week == RingWeek.jump && shares.any((v) => v > 1.1)
        ? RingDot.greatJump
        : shares.any((v) => v > 1.035)
        ? RingDot.newBest
        : RingDot.trained;
  }
  return ringsOf(dots: dots, now: now, past: _past(), exercises: done);
}

StrengthRings ringFirstWeek() => ringsOf(
  isFirst: true,
  dots: {
    for (final m in [Muscle.chest, Muscle.back, Muscle.quads, Muscle.shoulders])
      m: RingDot.trained,
  },
  exercises: [
    ringExercise('Bench press', Muscle.chest, 32),
    ringExercise('Barbell row', Muscle.back, 30),
    ringExercise('Front squat', Muscle.quads, 42),
    ringExercise('Overhead press', Muscle.shoulders, 22),
  ],
);

StrengthRings ringsUntrained() => ringsOf(past: _past());

StrengthRings ringsOnlyNew() => ringsOf(
  dots: {Muscle.chest: RingDot.trained},
  past: _past(),
  exercises: [ringExercise('Cable fly', Muscle.chest, 24)],
);

/// Core was done without weight only.
StrengthRings ringsWithoutWeight() =>
    ringsOf(dots: {Muscle.core: RingDot.trained}, past: _past());

/// +60% on one muscle and −50% on another.
StrengthRings ringsHuge() => ringsOf(
  dots: {
    Muscle.chest: RingDot.newBest,
    Muscle.quads: RingDot.trained,
    Muscle.back: RingDot.greatJump,
  },
  now: {Muscle.chest: 1.6, Muscle.quads: .5, Muscle.back: 1.6},
  past: _past(),
  exercises: [
    ringExercise('Bench press', Muscle.chest, 160, 100),
    ringExercise('Barbell row', Muscle.back, 1600, 1000),
    ringExercise(
      'Romanian deadlift with a very long name',
      Muscle.quads,
      50,
      100,
    ),
  ],
);
