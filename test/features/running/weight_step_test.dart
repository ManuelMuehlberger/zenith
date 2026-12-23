import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/features/running/weight_step.dart';

void main() {
  test('steps in kg follow the equipment (UN2)', () {
    double step(Equipment equipment, [double shown = 20]) =>
        weightStep(equipment, shown, WeightUnit.kg);

    expect(step(Equipment.barbell), 2.5);
    expect(step(Equipment.dumbbell), 2);
    expect(step(Equipment.dumbbell, 9), 1);
    expect(step(Equipment.machine), 5);
    expect(step(Equipment.cable), 2.5);
    expect(step(Equipment.bodyweight), 2.5);
  });

  test('steps in lb are 5, small dumbbells 2.5', () {
    expect(weightStep(Equipment.barbell, 20, WeightUnit.lb), 5);
    expect(weightStep(Equipment.dumbbell, 20, WeightUnit.lb), 2.5);
    expect(weightStep(Equipment.dumbbell, 30, WeightUnit.lb), 5);
  });

  test('the ruler names round numbers', () {
    expect([1, 2, 2.5, 5].map((step) => rulerMajor(step.toDouble()) * step), [
      10,
      10,
      10,
      25,
    ]);
  });
}
