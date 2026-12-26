import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/training.dart';

import '../../helpers/redesign_checks.dart';

void main() {
  testWidgets('shows its number and is silent', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpZ(
      tester,
      const PlateFace(
        weight: 1.25,
        unit: WeightUnit.kg,
        colours: PlateColours.iron,
      ),
    );

    expect(find.text('1.25'), findsOneWidget);
    expect(find.bySemanticsLabel('1.25'), findsNothing);
    expect(tester.getSize(find.byType(PlateFace)), const Size(54, 54));
    semantics.dispose();
  });

  testWidgets('a size that is off has grey text', (tester) async {
    await pumpZ(
      tester,
      const PlateFace(weight: 25, unit: WeightUnit.kg, off: true, size: 42),
    );

    expect(
      tester.widget<Text>(find.text('25')).style!.color,
      ZColors.light.inkSoft,
    );
  });

  testWidgets('fits large text', (tester) async {
    await expectFitsLargeText(
      tester,
      const PlateFace(weight: 1.25, unit: WeightUnit.kg),
    );
  });

  testWidgets('light and dark plates keep their rings in dark', (tester) async {
    for (final (weight, ring) in [
      (2.5, PlatePalette.ringOnLight),
      // What sets the black plate off from a dark sheet.
      (25.0, PlatePalette.ringOnDark),
    ]) {
      await pumpZ(
        tester,
        PlateFace(weight: weight, unit: WeightUnit.kg),
        dark: true,
      );

      expect(
        find.descendant(
          of: find.byType(PlateFace),
          matching: find.byType(CustomPaint),
        ),
        paints
          ..circle(color: ZColors.dark.shadow.withValues(alpha: 0.22))
          ..circle()
          ..circle(color: ring),
      );
    }
  });
}
