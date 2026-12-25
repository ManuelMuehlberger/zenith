import 'dumbbells.dart';
import 'exercise.dart';
import 'profile.dart';

/// The round values a wheel or ruler stops at: the multiples of [step], and
/// those of [coarse] above [from], which is a multiple of both.
///
/// A position counts these values from 0: 3 is the value at the third step, and
/// 3.5 lies halfway to the next one.
class StepGrid {
  const StepGrid(this.step, {this.from = double.infinity, double? coarse})
    : coarse = coarse ?? step;

  final double step;
  final double from;
  final double coarse;

  /// The step that leads up from [value].
  double stepAt(double value) => value < from ? step : coarse;

  double positionOf(double value) =>
      value <= from ? value / step : from / step + (value - from) / coarse;

  double valueAt(double position) {
    final turn = from / step;
    final value = position <= turn
        ? position * step
        : from + (position - turn) * coarse;
    return (value * 1000).round() / 1000;
  }

  /// [steps] values up or down from [value]. From a value between two, the
  /// first step goes to the next one in that direction.
  double next(double value, int steps) {
    if (steps == 0) return value;
    final position = positionOf(value);
    // Float noise must not turn a value on the grid into one beside it.
    final from = steps > 0
        ? (position + _near).floorToDouble()
        : (position - _near).ceilToDouble();
    return valueAt(from + steps);
  }

  @override
  bool operator ==(Object other) =>
      other is StepGrid &&
      other.step == step &&
      other.from == from &&
      other.coarse == coarse;

  @override
  int get hashCode => Object.hash(step, from, coarse);
}

const _near = 1e-6;

/// Rule UN2: the weights of [equipment] in [unit]. With the [dumbbells] of the
/// gym those are the sizes of a dumbbell.
StepGrid weightGrid(
  Equipment equipment,
  WeightUnit unit, {
  Dumbbells? dumbbells,
}) {
  if (equipment == Equipment.dumbbell && dumbbells != null) {
    return dumbbells.grid(unit);
  }
  if (unit == WeightUnit.lb) {
    return equipment == Equipment.dumbbell
        ? const StepGrid(2.5, from: 25, coarse: 5)
        : const StepGrid(5);
  }
  return switch (equipment) {
    Equipment.dumbbell => const StepGrid(1, from: 10, coarse: 2),
    Equipment.machine => const StepGrid(5),
    Equipment.barbell ||
    Equipment.cable ||
    Equipment.bodyweight => const StepGrid(2.5),
  };
}

/// The weight of the usual bar in [unit]: 20 kg or 45 lb (UN3).
double barWeight(WeightUnit unit) => unit == WeightUnit.kg ? 20 : 45;

/// The least that can be entered in [unit]. A barbell weighs at least as much
/// as the lightest bar there is.
double leastWeight(Equipment equipment, WeightUnit unit) =>
    equipment != Equipment.barbell
    ? 0
    : unit == WeightUnit.kg
    ? 5
    : 10;

/// Every how many steps the ruler draws a long line, so that it names a round
/// number.
int rulerMajor(double step) => step == 1
    ? 10
    : step == 2
    ? 5
    : step == 5
    ? 5
    : 4;

/// The most a wheel or ruler goes to, in either unit.
const heaviestShown = 999.0;

/// The most repetitions of one set.
const mostReps = 99;
