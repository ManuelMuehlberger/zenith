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
}
