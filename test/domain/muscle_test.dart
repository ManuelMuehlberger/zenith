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

  test('four muscles are split into parts, in display order', () {
    expect(
      {
        for (final muscle in Muscle.values)
          if (MusclePart.of(muscle).isNotEmpty)
            muscle: [for (final part in MusclePart.of(muscle)) part.label],
      },
      {
        Muscle.chest: ['Upper chest', 'Chest'],
        Muscle.back: ['Lats', 'Middle back', 'Lower back', 'Traps'],
        Muscle.shoulders: [
          'Front shoulders',
          'Side shoulders',
          'Rear shoulders',
        ],
        Muscle.core: ['Abs', 'Obliques'],
      },
    );
    expect(MusclePart.rearShoulders.short, 'Rear');
    expect(MusclePart.lats.short, 'Lats');
  });
}
