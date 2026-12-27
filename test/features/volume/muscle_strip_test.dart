import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/volume/muscle_strip.dart';
import 'package:zenith/theme/palettes.dart';

import '../../helpers/dark.dart';
import '../../helpers/redesign_checks.dart';

void main() {
  test('goes from grey to the strong tone of the figure', () {
    Color shade(double value) =>
        MuscleStrip.shade(FigureTones.inLight.heat, value, 10);

    expect(shade(0), FigureTones.inLight.heat[0]);
    expect(shade(1), FigureTones.inLight.heat[1]);
    expect(shade(5), FigureTones.inLight.heat[2]);
    expect(shade(10), FigureTones.inLight.heat[3]);
  });

  test('says in how many weeks the muscle was trained', () {
    const strip = MuscleStrip(values: [0, 2, 0, 3], max: 5);

    expect(strip.spoken, 'trained in 2 of 4 weeks');
  });

  test('counts the periods of All by their name', () {
    const strip = MuscleStrip(values: [1, 2], max: 2, unit: 'quarter');

    expect(strip.spoken, 'trained in 2 of 2 quarters');
  });

  testWidgets('draws one field for each block in a narrow row', (tester) async {
    await pumpZ(
      tester,
      const Center(
        child: SizedBox(
          width: 100,
          child: MuscleStrip(values: [0, 1, 2], max: 2, picked: 1),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(
      find.descendant(
        of: find.byType(MuscleStrip),
        matching: find.byType(CustomPaint),
      ),
      paints
        ..rrect(color: FigureTones.inLight.heat[0].withValues(alpha: 0.35))
        ..rrect(color: FigureTones.inLight.heat[2])
        ..rrect(color: FigureTones.inLight.heat[3].withValues(alpha: 0.35)),
    );
  });

  testWidgets('is brighter the more sets in dark', (tester) async {
    await pumpZ(
      tester,
      inDark(const MuscleStrip(values: [0, 1, 5, 10], max: 10)),
    );

    final heat = FigureTones.inDark.heat;
    expect(
      [for (final color in heat) color.computeLuminance()],
      orderedEquals(
        [for (final color in heat) color.computeLuminance()]..sort(),
      ),
    );
    expect(
      find.descendant(
        of: find.byType(MuscleStrip),
        matching: find.byType(CustomPaint),
      ),
      paints
        ..rrect(color: heat[0])
        ..rrect(color: heat[1])
        ..rrect(color: heat[2])
        ..rrect(color: heat[3]),
    );
  });
}
