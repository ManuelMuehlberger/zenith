import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/domain/profile.dart';

void main() {
  test('a new profile and a changed copy', () {
    final profile = Profile(name: 'Alex');
    final changed = profile.copyWith(
      figure: FigureShape.male,
      unit: WeightUnit.lb,
      weeklyGoal: 4,
      restSeconds: 90,
      vibrate: false,
    );

    expect([profile.weeklyGoal, profile.restSeconds], [3, 120]);
    expect(changed.name, 'Alex');
    expect(changed.unit, WeightUnit.lb);
    expect(changed.copyWith(name: 'Sam').vibrate, isFalse);
  });

  test('the settings of rest and plates', () {
    const profile = Profile(name: 'Alex');
    final changed = profile.copyWith(
      restTimer: false,
      plateColours: PlateColours.iron,
      platesOffKg: [25],
      platesOffLb: [35],
    );

    expect(
      (profile.restTimer, profile.plateColours),
      (true, PlateColours.zenith),
    );
    // 15 kg is off until it is switched on.
    expect(profile.platesOffKg, [15.0]);
    expect(profile.platesOffLb, isEmpty);
    final copy = changed.copyWith();
    expect((copy.restTimer, copy.plateColours), (false, PlateColours.iron));
    expect(copy.platesOffKg, [25.0]);
    expect(copy.platesOffLb, [35.0]);
  });
}
