import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/training/dumbbell_scene.dart';
import 'package:zenith/ui/training/solid_plates.dart';

import '../../helpers/letters.dart';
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

  testWidgets('its scale can be read on a dark sheet', (tester) async {
    final numbers = SolidNumbers();
    addTearDown(numbers.dispose);
    final scene = DumbbellScene(
      marks: const [
        (shown: 10, kg: 10, own: false),
        (shown: 12, kg: 12, own: false),
      ],
      at: () => 1,
      numbers: numbers,
      tones: PickerTones.dark,
      ink: ZColors.dark.ink,
    );
    await pumpZ(
      tester,
      CustomPaint(size: const Size(350, DumbbellScene.high), painter: scene),
      dark: true,
    );

    expect(
      find.byWidgetPredicate((w) => w is CustomPaint && w.painter == scene),
      paints
        ..rect(color: ZColors.dark.ink)
        ..rect(color: PickerTones.dark.solidTick)
        ..rect(color: PlatePalette.solidAccent)
        ..path(color: PickerTones.dark.solidShade),
    );
  });

  test('the numbers keep their size while the sheet slides', () {
    final numbers = SolidNumbers();
    addTearDown(numbers.dispose);
    final scene = DumbbellScene(
      marks: const [
        (shown: 10, kg: 10, own: false),
        (shown: 12, kg: 12, own: true),
      ],
      at: () => 1,
      numbers: numbers,
    );
    Set<Letters> at(double down) =>
        lettersIn((canvas) => scene.draw(canvas, 0), down: down);

    expect(at(0), isNotEmpty);
    expect(at(531.7), at(0));
  });
}
