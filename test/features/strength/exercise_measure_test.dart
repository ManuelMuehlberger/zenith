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
}
