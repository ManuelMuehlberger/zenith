import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/running/lighter_card.dart';

import '../../helpers/redesign_checks.dart';

void main() {
  testWidgets('says how long it has been and takes a choice', (tester) async {
    final semantics = tester.ensureSemantics();
    final chosen = <int>[];
    await pumpZ(
      tester,
      Material(
        child: LighterCard(
          offer: (days: 121, percent: 10),
          onChoose: chosen.add,
        ),
      ),
    );

    expect(find.text('Start lighter?'), findsOneWidget);
    expect(find.text('You last worked out 4 months ago.'), findsOneWidget);
    expect(
      tester.getSemantics(find.bySemanticsLabel('10% less')),
      isSemantics(isSelected: true),
    );
    await tester.tap(find.text('As before'));
    await tester.tap(find.text('20% less'));
    expect(chosen, [0, 20]);
    semantics.dispose();
  });

  for (final dark in [false, true]) {
    testWidgets('leaves the sentence out with very large text, dark $dark', (
      tester,
    ) async {
      final card = Material(
        child: LighterCard(offer: (days: 121, percent: 10), onChoose: (_) {}),
      );
      await pumpZ(tester, card, textScale: 1.5, dark: dark);
      expect(find.text('You last worked out 4 months ago.'), findsOneWidget);

      await pumpZ(tester, card, textScale: 2, dark: dark);
      expect(find.text('You last worked out 4 months ago.'), findsNothing);
      expect(find.text('Start lighter?'), findsOneWidget);
      expect(find.text('10% less'), findsOneWidget);
      await expectLater(tester, meetsGuideline(textContrastGuideline));
    });
  }
}
