import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/first_start/welcome_art.dart';

import '../../helpers/dark.dart';
import '../../helpers/redesign_checks.dart';

void main() {
  testWidgets('paints its tiles at the given height and nothing loops', (
    tester,
  ) async {
    await pumpZ(
      tester,
      const SizedBox(width: 390, child: WelcomeArt(height: 300)),
    );

    expect(tester.getSize(find.byType(WelcomeArt)), const Size(390, 300));
    expect(tester.takeException(), isNull);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('is the same picture in both appearances', (tester) async {
    Future<CustomPainter?> painter(Brightness brightness) async {
      await pumpZ(
        tester,
        inDark(
          const WelcomeArt(height: 300),
          dark: brightness == Brightness.dark,
        ),
      );
      return tester
          .widget<CustomPaint>(
            find.descendant(
              of: find.byType(WelcomeArt),
              matching: find.byType(CustomPaint),
            ),
          )
          .painter;
    }

    final light = await painter(Brightness.light);
    expect(await painter(Brightness.dark), same(light));
  });
}
