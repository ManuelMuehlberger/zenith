import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/features/exercises/exercise_measure.dart';

import '../strength/strength_harness.dart';

ExerciseReport _report({
  double? bestKg,
  ExerciseKind kind = ExerciseKind.strength,
  List<ExerciseSession> sessions = const [],
}) => ExerciseReport(
  exercise: exercise('a', kind: kind),
  sessions: sessions,
  bestKg: bestKg,
);

ExerciseMeasure _of(ExerciseReport report) =>
    ExerciseMeasure.of(report, Timeframe.months6, today);

void main() {
  test('goes by weight, without it by reps, for cardio by time', () {
    const sets = [SetEntry.strength(reps: 8, kg: 40)];
    final heavy = session(sets, oneRepMaxKg: 50);
    expect(_of(_report(sessions: [heavy])), ExerciseMeasure.weight);
    expect(_of(_report()), ExerciseMeasure.reps);
    expect(_of(_report(kind: ExerciseKind.cardio)), ExerciseMeasure.time);
  });

  test('follows weight added only sometimes by the latest and by half', () {
    const bare = [SetEntry.strength(reps: 9, kg: 0)];
    const added = [SetEntry.strength(reps: 6, kg: 10)];
    ExerciseMeasure of(List<bool> weighted) => _of(
      _report(
        bestKg: 10,
        sessions: [
          for (final (index, had) in weighted.indexed)
            had
                ? session(added, ago: 30 - index, oneRepMaxKg: 12)
                : session(bare, ago: 30 - index),
        ],
      ),
    );

    expect(of([false, true]), ExerciseMeasure.weight);
    expect(of([true, false]), ExerciseMeasure.reps);
    expect(of([false, false, true]), ExerciseMeasure.reps);
    // In reps the number is that of the latest workout, not of the best.
    final mixed = [
      session(added, ago: 9, oneRepMaxKg: 12),
      session(bare, ago: 5),
      session(const [SetEntry.strength(reps: 4, kg: 0)]),
    ];
    expect(ExerciseMeasure.reps.current(mixed), 2);
  });

  test('the body weight alone does not make it follow the weight', () {
    final sessions = [
      session(
        const [SetEntry.strength(reps: 12, kg: 0)],
        ago: 9,
        oneRepMaxKg: 112,
        bodyKg: 80,
      ),
      session(
        const [SetEntry.strength(reps: 9, kg: 0)],
        oneRepMaxKg: 104,
        bodyKg: 80,
      ),
    ];

    expect(_of(_report(sessions: sessions)), ExerciseMeasure.reps);
    expect(ExerciseMeasure.reps.current(sessions), 0);
  });

  test('takes the latest estimate and the best count', () {
    final sessions = [
      session(const [SetEntry.strength(reps: 12, kg: 0)], oneRepMaxKg: 60),
      session(const [SetEntry.strength(reps: 8, kg: 0)], oneRepMaxKg: 50),
      session(const [SetEntry.strength(reps: 9, kg: 0)]),
    ];

    expect(ExerciseMeasure.weight.current(sessions), 1);
    expect(
      ExerciseMeasure.reps.current([
        for (final done in sessions) session(done.sets),
      ]),
      0,
    );
    expect(ExerciseMeasure.reps.valueOf(sessions.first), 12);
  });

  test('writes its values', () {
    expect(ExerciseMeasure.weight.text(75.9, WeightUnit.kg), '76 kg');
    expect(ExerciseMeasure.reps.text(1, WeightUnit.kg), '1 rep');
    expect(ExerciseMeasure.time.text(624, WeightUnit.kg), '10:24');
  });

  test('leaves the weight to its own column', () {
    const sets = [
      SetEntry.strength(reps: 8, kg: 60),
      SetEntry.strength(reps: 7, kg: 62.5),
    ];

    expect(repsOnlyText(sets, WeightUnit.kg), '8, 7 reps');
    expect(topWeightText(sets, WeightUnit.kg), '62.5 kg');
    expect(
      topWeightText(const [SetEntry.strength(reps: 8, kg: 0)], WeightUnit.kg),
      '',
    );
  });

  test('charts six months, the weighted workouts only', () {
    const sets = [SetEntry.strength(reps: 8, kg: 60)];
    final old = session(sets, ago: 200, oneRepMaxKg: 70);
    final bare = session(const [SetEntry.strength(reps: 9, kg: 0)], ago: 20);
    final recent = session(sets, ago: 100, oneRepMaxKg: 76);
    final sessions = [old, recent, bare];
    List<ExerciseSession> charted(ExerciseMeasure measure) =>
        measure.charted(sessions, Timeframe.days7, today);

    expect(charted(ExerciseMeasure.weight), [recent]);
    expect(charted(ExerciseMeasure.reps), [recent, bare]);
    // Nothing that recent: all of them, never an empty chart.
    expect(ExerciseMeasure.weight.charted([old], Timeframe.weeks4, today), [
      old,
    ]);
  });

  test('stands the stairs on the heaviest set', () {
    final done = session(const [
      SetEntry.strength(reps: 12, kg: 50),
      SetEntry.strength(reps: 3, kg: 60),
      SetEntry.strength(reps: 5, kg: 60),
    ]);

    expect(ExerciseMeasure.weight.stepOf(done), 60);
    expect(ExerciseMeasure.weight.setOf(done).reps, 5);
    expect(ExerciseMeasure.weight.setLabel, 'Heaviest set');
    expect(ExerciseMeasure.reps.stepOf(done), 12);
    expect(ExerciseMeasure.reps.setLabel, 'Best set');
  });

  test('writes the numbers on the steps', () {
    String on(ExerciseMeasure measure, double value, WeightUnit unit) =>
        measure.stepText(value, unit, withUnit: true);

    expect(ExerciseMeasure.weight.stepText(47.5, WeightUnit.kg), '47.5');
    expect(on(ExerciseMeasure.weight, 60, WeightUnit.lb), '132.5 lb');
    expect(on(ExerciseMeasure.reps, 12, WeightUnit.kg), '12 reps');
    expect(on(ExerciseMeasure.time, 90, WeightUnit.kg), '1:30');
  });
}
