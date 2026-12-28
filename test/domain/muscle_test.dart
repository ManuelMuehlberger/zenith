import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/muscle.dart';

void main() {
  test('the eleven groups in display order', () {
    expect(Muscle.values.map((muscle) => muscle.label), [
      'Chest',
      'Back',
      'Shoulders',
      'Biceps',
      'Triceps',
      'Forearms',
      'Core',
      'Quads',
      'Hamstrings',
      'Glutes',
      'Calves',
    ]);
  });
}
