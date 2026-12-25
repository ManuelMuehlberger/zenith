import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/training/fading_edges.dart';

import '../../helpers/redesign_checks.dart';

void main() {
  testWidgets('fades above, and below only when asked', (tester) async {
    for (final below in [false, true]) {
      await pumpZ(
        tester,
        SizedBox(
          height: 100,
          child: FadingEdges(below: below, child: const SizedBox.expand()),
        ),
      );
      final box = tester.widget<DecoratedBox>(
        find.descendant(
          of: find.byType(FadingEdges),
          matching: find.byType(DecoratedBox),
        ),
      );
      final colours =
          ((box.decoration as BoxDecoration).gradient! as LinearGradient)
              .colors;
      final card = tester.element(find.byType(FadingEdges)).z.card;
      expect(colours.first, card);
      expect(colours.last == card, below);
    }
  });
}
