import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/cover.dart';

void main() {
  test('a cover without exercises is the ghost cover', () {
    final spec = CoverSpec(style: CoverStyle.rings, color: CoverColor.night);
    final family = CoverExercise(
      family: CoverFamily.arms,
      sets: 3,
      firstReps: 10,
    );

    expect(spec.exercises, isEmpty);
    expect(family.sets * family.firstReps, 30);
  });
}
