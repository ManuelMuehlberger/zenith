import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/exercises/media_deck.dart';
import 'package:zenith/ui/surfaces.dart';

import '../../helpers/redesign_checks.dart';

void main() {
  Future<void> pump(WidgetTester tester, int count, {bool calm = false}) =>
      pumpZ(
        tester,
        ZPage(
          header: const SizedBox(),
          children: [
            MediaDeck(
              cards: [
                for (var i = 0; i < count; i++)
                  SizedBox(key: ValueKey(i), height: 200.0 + 50 * i),
              ],
            ),
          ],
        ),
        size: referenceSize,
        calm: calm,
      );
  Rect card(WidgetTester tester, int i) =>
      tester.getRect(find.byKey(ValueKey(i)));

  testWidgets('one card is as wide as the page and does not scroll', (
    tester,
  ) async {
    await pump(tester, 1);

    expect(find.byType(SingleChildScrollView), findsNothing);
    expect(card(tester, 0).left, 12);
    expect(card(tester, 0).right, 378);
  });

  testWidgets('two stand side by side, equally high, as on Home', (
    tester,
  ) async {
    await pump(tester, 2);

    expect(card(tester, 0).left, 12);
    expect(card(tester, 0).size, const Size(322, 250));
    expect(card(tester, 1).left, 344);

    await tester.fling(
      find.byType(SingleChildScrollView),
      const Offset(-80, 0),
      800,
    );
    await tester.pumpAndSettle();
    expect(card(tester, 1).right, 378);
  });

  testWidgets('a tap on the edge of a card brings it in', (tester) async {
    await pump(tester, 3);

    // Right at the edge of the screen.
    await tester.tapAt(Offset(388, card(tester, 1).center.dy));
    await tester.pumpAndSettle();
    expect(card(tester, 1).left, 34);

    await tester.tapAt(card(tester, 0).centerRight - const Offset(8, 0));
    await tester.pumpAndSettle();
    expect(card(tester, 0).left, 12);
  });

  testWidgets('the tap jumps with reduced motion', (tester) async {
    await pump(tester, 2, calm: true);

    await tester.tapAt(card(tester, 1).centerLeft + const Offset(20, 0));
    await tester.pump();

    expect(card(tester, 1).right, 378);
    expect(tester.hasRunningAnimations, isFalse);
  });
}
