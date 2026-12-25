import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/dumbbells.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/weight_step.dart';
import 'package:zenith/domain/wording.dart';

void main() {
  test('steps in kg follow the equipment (UN2)', () {
    double step(Equipment equipment, [double shown = 20]) =>
        weightGrid(equipment, WeightUnit.kg).stepAt(shown);

    expect(step(Equipment.barbell), 2.5);
    expect(step(Equipment.dumbbell), 2);
    expect(step(Equipment.dumbbell, 9), 1);
    expect(step(Equipment.machine), 5);
    expect(step(Equipment.cable), 2.5);
    expect(step(Equipment.bodyweight), 2.5);
  });

  test('the dumbbells of the gym are only for dumbbells', () {
    final gym = Dumbbells.usual(WeightUnit.kg).withOwn(28.5);
    double next(Equipment equipment) =>
        weightGrid(equipment, WeightUnit.kg, dumbbells: gym).next(28, 1);

    expect(next(Equipment.dumbbell), 28.5);
    expect(next(Equipment.machine), 30);
  });

  test('steps in lb are 5, small dumbbells 2.5', () {
    double step(Equipment equipment, double shown) =>
        weightGrid(equipment, WeightUnit.lb).stepAt(shown);

    expect(step(Equipment.barbell, 20), 5);
    expect(step(Equipment.dumbbell, 20), 2.5);
    expect(step(Equipment.dumbbell, 30), 5);
  });

  test('a value beside the grid goes to the next one, not a step further', () {
    const grid = StepGrid(5);

    expect(grid.next(132.5, 1), 135);
    expect(grid.next(132.5, 2), 140);
    expect(grid.next(132.5, -1), 130);
    expect(grid.next(135, 1), 140);
    expect(grid.next(135, -1), 130);
    expect(grid.next(135.00000001, 1), 140);
    expect(grid.next(134.99999999, -1), 130);
    expect(grid.next(132.5, 0), 132.5);
  });

  test('the step of a dumbbell changes in both directions', () {
    final kg = weightGrid(Equipment.dumbbell, WeightUnit.kg);
    expect(
      [kg.next(9, 1), kg.next(10, 1), kg.next(12, -1), kg.next(10, -1)],
      [10, 12, 10, 9],
    );
    expect([kg.next(9.5, 1), kg.next(11, 1), kg.next(11, -1)], [10, 12, 10]);

    final lb = weightGrid(Equipment.dumbbell, WeightUnit.lb);
    expect(
      [lb.next(25, 1), lb.next(30, -1), lb.next(25, -1), lb.next(23, 1)],
      [30, 25, 22.5, 25],
    );
  });

  test('every kg value in lb steps to round values and back', () {
    for (final equipment in Equipment.values) {
      final grid = weightGrid(equipment, WeightUnit.lb);
      for (var kg = 1.0; kg <= 300; kg += 0.25) {
        final shown = shownWeight(kg, WeightUnit.lb);
        expect(shown % 0.5, 0, reason: '$kg kg');
        final more = grid.next(shown, 1);
        final less = grid.next(shown, -1);
        expect(more, greaterThan(shown), reason: '$kg kg');
        expect(less, lessThan(shown), reason: '$kg kg');
        expect(more - shown, lessThanOrEqualTo(grid.stepAt(shown)));
        final back = grid.next(more, -1);
        expect(back % grid.stepAt(back), 0, reason: '$kg kg');
        expect(grid.next(back, 1), more, reason: '$kg kg');
      }
    }
  });

  test('a position counts the values of the grid', () {
    const grid = StepGrid(1, from: 10, coarse: 2);

    expect([grid.positionOf(7), grid.positionOf(16)], [7, 13]);
    expect([grid.valueAt(7), grid.valueAt(13)], [7, 16]);
    expect(grid, const StepGrid(1, from: 10, coarse: 2));
    expect(grid, isNot(const StepGrid(1)));
  });

  test('the ruler names round numbers', () {
    expect([1, 2, 2.5, 5].map((step) => rulerMajor(step.toDouble()) * step), [
      10,
      10,
      10,
      25,
    ]);
  });

  test('a barbell weighs at least as much as a light bar', () {
    expect(leastWeight(Equipment.barbell, WeightUnit.kg), 5);
    expect(leastWeight(Equipment.barbell, WeightUnit.lb), 10);
    expect(leastWeight(Equipment.dumbbell, WeightUnit.kg), 0);
    expect(barWeight(WeightUnit.kg), 20);
    expect(barWeight(WeightUnit.lb), 45);
  });
}
