import '../../domain/exercise.dart';
import '../../domain/profile.dart';

/// Rule UN2. [shown] is the weight as a number of [unit].
double weightStep(Equipment equipment, double shown, WeightUnit unit) {
  if (unit == WeightUnit.lb) {
    return equipment == Equipment.dumbbell && shown < 25 ? 2.5 : 5;
  }
  return switch (equipment) {
    Equipment.dumbbell => shown < 10 ? 1 : 2,
    Equipment.machine => 5,
    Equipment.barbell || Equipment.cable || Equipment.bodyweight => 2.5,
  };
}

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
