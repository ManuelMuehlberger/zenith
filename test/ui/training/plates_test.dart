import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/ui/training/plates.dart';

const lbInKg = 0.45359237;

void main() {
  test('loads the fewest plates, and the nearest lower weight', () {
    List<double> side(double shown, WeightUnit unit) => [
      for (final plate in plateLoad(
        unit == WeightUnit.kg ? shown : shown * lbInKg,
        unit,
      ))
        platesOf(unit)[plate].$1,
    ];

    expect(side(20, WeightUnit.kg), isEmpty);
    expect(side(21, WeightUnit.kg), isEmpty);
    expect(side(22.5, WeightUnit.kg), [1.25]);
    expect(side(62.5, WeightUnit.kg), [20, 1.25]);
    expect(side(100, WeightUnit.kg), [20, 20]);
    expect(side(137.5, WeightUnit.kg), [25, 25, 5, 2.5, 1.25]);
    expect(side(260, WeightUnit.kg), [25, 25, 25, 25, 20]);
    expect(side(45, WeightUnit.lb), isEmpty);
    expect(side(135, WeightUnit.lb), [45]);
    expect(side(165, WeightUnit.lb), [35, 25]);
  });

  test('the plates and the number beside them say the same', () {
    // 61.2 kg is 134.92 lb and is written as 135.
    expect(plateLoad(61.2, WeightUnit.lb), [0]);
    expect(loadedWeight(61.2, WeightUnit.lb), 135);
    // 60 kg is written as 132.5 lb, which the bar cannot hold.
    expect(loadedWeight(60, WeightUnit.lb), 130);
    expect(loadedWeight(10, WeightUnit.kg), 10);
    expect(loadedWeight(20, WeightUnit.kg), 20);
  });
}
