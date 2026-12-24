import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/features/strength/exercise_measure.dart';

import 'strength_harness.dart';

ExerciseReport _report({
  double? bestKg,
  ExerciseKind kind = ExerciseKind.strength,
}) => ExerciseReport(
  exercise: exercise('a', kind: kind),
  sessions: const [],
  bestKg: bestKg,
);

void main() {
  test('goes by weight, without it by reps, for cardio by time', () {
    expect(ExerciseMeasure.of(_report(bestKg: 40)), ExerciseMeasure.weight);
    expect(ExerciseMeasure.of(_report()), ExerciseMeasure.reps);
    expect(
      ExerciseMeasure.of(_report(kind: ExerciseKind.cardio)),
      ExerciseMeasure.time,
    );
  });

  test('takes the latest estimate and the best count', () {
    final sessions = [
      session(const [SetEntry.strength(reps: 12, kg: 0)], oneRepMaxKg: 60),
      session(const [SetEntry.strength(reps: 8, kg: 0)], oneRepMaxKg: 50),
      session(const [SetEntry.strength(reps: 9, kg: 0)]),
    ];

    expect(ExerciseMeasure.weight.current(sessions), 1);
    expect(ExerciseMeasure.reps.current(sessions), 0);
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

  test('after many workouts the older ones share bars', () {
    final sessions = [
      for (var i = 0; i < 200; i++)
        session(
          const [SetEntry.strength(reps: 8, kg: 60)],
          ago: 200 - i,
          oneRepMaxKg: 40.0 + i,
        ),
    ];

    final bars = ExerciseMeasure.weight.bars(sessions);

    expect(bars, hasLength(36));
    // The newest 24 one by one, before them the best of each group.
    expect(bars.sublist(12), sessions.sublist(176));
    expect(bars[11], same(sessions[175]));
    expect(ExerciseMeasure.weight.bars(sessions.sublist(164)), hasLength(36));
    expect(ExerciseMeasure.weight.bars(sessions.sublist(170)), hasLength(30));
  });
}
