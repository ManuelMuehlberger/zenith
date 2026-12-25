import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/training/dumbbell_scene.dart';
import 'package:zenith/ui/training/solid_plates.dart';

import '../../helpers/redesign_checks.dart';

void main() {
  testWidgets('draws every size, also between two', (tester) async {
    final numbers = SolidNumbers();
    addTearDown(numbers.dispose);
    final marks = <DumbbellMark>[
      for (final size in [0.0, 1.0, 28.5, 453.5])
        (shown: size, kg: size, own: size == 28.5),
    ];
    for (final at in [0.0, .5, 1.4, 3.0]) {
      await pumpZ(
        tester,
        CustomPaint(
          size: const Size(350, DumbbellScene.high),
          painter: DumbbellScene(marks: marks, at: () => at, numbers: numbers),
        ),
      );
      expect(tester.takeException(), isNull);
    }
  });
}
