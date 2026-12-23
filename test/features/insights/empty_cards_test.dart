import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/insights/empty_cards.dart';

import '../../helpers/redesign_checks.dart';
import 'insights_harness.dart';

void main() {
  for (final (card, text, height) in [
    (
      const EmptyWorkoutsCard(),
      'Every workout you finish is kept here.',
      176.0,
    ),
    (const EmptyVolumeCard(), 'Starts with your first workout.', 196.0),
    (const EmptyStrengthCard(), 'Starts when you repeat an exercise.', 196.0),
  ]) {
    testWidgets('says "$text"', (tester) async {
      // The half cards are as wide as on the page.
      final width = card is EmptyWorkoutsCard ? 390.0 : 202.0;
      await pumpCard(tester, card, width: width);

      expect(find.text(text), findsOneWidget);
      expect(tester.getSize(find.byWidget(card)).height, height);
      expect(
        find
            .descendant(
              of: find.byWidget(card),
              matching: find.byType(CustomPaint),
            )
            .last,
        paints..path(),
      );
    });

    testWidgets('grows with large text: $text', (tester) async {
      await pumpCard(tester, card, textScale: 2, width: 202);

      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byWidget(card)).height, greaterThan(height));
      await expectAccessibleTargets(tester);
    });
  }
}
