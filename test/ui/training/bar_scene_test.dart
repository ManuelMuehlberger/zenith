import 'dart:ui' show PictureRecorder;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/ui/training/bar_scene.dart';
import 'package:zenith/ui/training/plate_stack.dart';
import 'package:zenith/ui/training/solid_plates.dart';

import '../../helpers/dark.dart';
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

  test('only a loaded bar has a clip', () async {
    final numbers = SolidNumbers();
    addTearDown(numbers.dispose);
    BarScene scene(PlateStack stack) => BarScene(
      SolidPlates(
        stack: stack,
        unit: WeightUnit.kg,
        colours: PlateColours.zenith,
        numbers: numbers,
      ),
    );
    Future<int> clips(PlateStack stack) async {
      final recorder = PictureRecorder();
      scene(stack).paint(Canvas(recorder), const Size(390, BarScene.tallest));
      final image = await recorder.endRecording().toImage(390, 270);
      final data = (await image.toByteData())!.buffer.asUint8List();
      image.dispose();
      var orange = 0;
      for (var i = 0; i < data.length; i += 4) {
        final (r, g, b) = (data[i], data[i + 1], data[i + 2]);
        if (r > 180 && g < 110 && b < 90) orange++;
      }
      return orange;
    }

    // Only the handle of the clip is orange: 25 kg is black.
    final stack = PlateStack(wide: (_) => .3, room: BarScene.room);
    expect(await clips(stack), 0);
    stack
      ..show([25])
      ..step(.2)
      ..step(.2);
    final coming = await clips(stack);
    while (stack.step(.2)) {}
    final on = await clips(stack);
    expect(on, greaterThan(40));
    expect(coming, lessThan(on));
  });

  test('its shadows follow the appearance of the sheet', () {
    final numbers = SolidNumbers();
    addTearDown(numbers.dispose);
    for (final tones in [PickerTones.light, PickerTones.dark]) {
      final scene = BarScene(
        SolidPlates(
          stack: PlateStack(wide: (_) => .3, room: BarScene.room)
            ..show([25], still: true),
          unit: WeightUnit.kg,
          colours: PlateColours.zenith,
          numbers: numbers,
          tones: tones,
        ),
      );
      expect(
        (Canvas canvas) => scene.paint(canvas, const Size(390, 270)),
        paintsColour(tones.solidShade),
      );
    }
  });
}
