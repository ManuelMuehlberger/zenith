import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/home/deck_swipe.dart';
import 'package:zenith/features/home/workout_deck.dart';

import 'home_harness.dart';

void main() {
  Widget deck(int count, {Object? front}) => WorkoutDeck(
    front: front,
    cards: [
      for (var i = 0; i < count; i++)
        SizedBox(key: ValueKey(i), height: 200, child: Text('card $i')),
    ],
    last: const SizedBox(key: Key('last')),
  );

  double left(WidgetTester tester, int i) =>
      tester.getTopLeft(find.byKey(ValueKey(i))).dx;

  testWidgets('the next card shows at the edge', (tester) async {
    await pumpPart(tester, deck(3));

    expect(left(tester, 0), 12);
    expect(tester.getSize(find.byKey(const ValueKey(0))).width, 322);
    expect(left(tester, 1), 344);
  });

  testWidgets('it tells its cards how far they are from the middle', (
    tester,
  ) async {
    await pumpPart(tester, deck(3));
    double place(int i) =>
        DeckSwipe.of(tester.element(find.byKey(ValueKey(i)))).value;
    await tester.fling(
      find.byType(SingleChildScrollView),
      const Offset(-80, 0),
      800,
    );
    await tester.pumpAndSettle();
    expect(place(0), greaterThan(0.8));
    expect(place(1), closeTo(0, 0.001));
    expect(place(2), lessThan(-0.8));
  });

  testWidgets('a swipe brings one card into the middle', (tester) async {
    await pumpPart(tester, deck(10));
    final strip = find.byType(SingleChildScrollView);

    await tester.fling(strip, const Offset(-80, 0), 800);
    await tester.pumpAndSettle();
    expect(left(tester, 1), 34);

    await tester.fling(strip, const Offset(80, 0), 800);
    await tester.pumpAndSettle();
    expect(left(tester, 0), 12);

    // Let go without speed, it settles on the nearest one.
    await tester.timedDrag(
      strip,
      const Offset(-220, 0),
      const Duration(seconds: 2),
    );
    await tester.pumpAndSettle();
    expect(left(tester, 1), 34);
  });

  testWidgets('it still stops at each card after more of them came', (
    tester,
  ) async {
    await pumpPart(tester, deck(1));
    await pumpPart(tester, deck(4));
    final strip = find.byType(SingleChildScrollView);

    await tester.fling(strip, const Offset(-120, 0), 6000);
    await tester.pumpAndSettle();
    expect(left(tester, 1), 34);
  });

  testWidgets('the row keeps its place when the number of cards changes', (
    tester,
  ) async {
    await pumpPart(tester, deck(4));
    final strip = find.byType(SingleChildScrollView);
    await tester.fling(strip, const Offset(-80, 0), 800);
    await tester.pumpAndSettle();

    for (final count in [6, 3]) {
      await pumpPart(tester, deck(count));
      expect(left(tester, 1), 34);
      await tester.pumpAndSettle();
      expect(left(tester, 1), 34);
    }
    await tester.fling(strip, const Offset(-120, 0), 6000);
    await tester.pumpAndSettle();
    expect(left(tester, 2), 34);
  });

  testWidgets('even a hard swipe passes only one card', (tester) async {
    await pumpPart(tester, deck(10));
    final strip = find.byType(SingleChildScrollView);

    for (final i in [1, 2]) {
      await tester.fling(strip, const Offset(-120, 0), 6000);
      await tester.pumpAndSettle();
      expect(left(tester, i), 34);
    }
  });

  testWidgets('a swipe can start at the edge of the screen', (tester) async {
    await pumpPart(tester, deck(3));
    await tester.flingFrom(
      Offset(388, tester.getCenter(find.byKey(const ValueKey(1))).dy),
      const Offset(-80, 0),
      800,
    );
    await tester.pumpAndSettle();
    expect(left(tester, 1), 34);
  });

  testWidgets('it goes back to the first card when that one changes', (
    tester,
  ) async {
    await pumpPart(tester, deck(3, front: 'a'));
    await tester.fling(
      find.byType(SingleChildScrollView),
      const Offset(-80, 0),
      800,
    );
    await tester.pumpAndSettle();
    expect(left(tester, 1), 34);

    await pumpPart(tester, deck(3, front: 'a'));
    await tester.pumpAndSettle();
    expect(left(tester, 1), 34, reason: 'the first card is the same');

    await pumpPart(tester, deck(3, front: 'b'));
    await tester.pumpAndSettle();
    expect(left(tester, 0), 12);
  });

  testWidgets('it ends with the last card at the right margin', (tester) async {
    await pumpPart(tester, deck(2));
    for (var i = 0; i < 4; i++) {
      await tester.fling(
        find.byType(SingleChildScrollView),
        const Offset(-300, 0),
        1500,
      );
      await tester.pumpAndSettle();
    }

    expect(tester.getTopRight(find.byKey(const Key('last'))).dx, 378);
  });
}
