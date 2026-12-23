import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/home/workout_deck.dart';

import 'home_harness.dart';

void main() {
  Widget deck(int count) => WorkoutDeck(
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
