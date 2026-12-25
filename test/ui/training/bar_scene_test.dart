import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/ui/training/bar_scene.dart';
import 'package:zenith/ui/training/plate_stack.dart';
import 'package:zenith/ui/training/solid_plates.dart';

import '../../helpers/redesign_checks.dart';

void main() {
  testWidgets('a plate can be drawn on its way', (tester) async {
    final numbers = SolidNumbers();
    addTearDown(numbers.dispose);
    final stack = PlateStack(wide: (_) => .3, room: BarScene.room)
      ..show([25, 5], still: true)
      ..show([25, 10, 5]);
    for (var i = 0; i < 4; i++) {
      stack.step(.2);
      await pumpZ(
        tester,
        CustomPaint(
          key: ValueKey(i),
          size: const Size(350, BarScene.tallest),
          painter: BarScene(
            SolidPlates(
              stack: stack,
              unit: WeightUnit.kg,
              colours: PlateColours.iron,
              numbers: numbers,
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    }
  });
}
