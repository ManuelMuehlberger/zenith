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
}
