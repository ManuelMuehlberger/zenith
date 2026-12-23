import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/first_start/welcome_art.dart';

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
}
