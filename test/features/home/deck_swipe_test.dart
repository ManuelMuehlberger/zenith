import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/home/deck_swipe.dart';
import 'package:zenith/features/home/workout_deck.dart';

import '../../helpers/redesign_checks.dart';

void main() {
  Widget deck() => WorkoutDeck(
    cards: [
      for (var i = 0; i < 3; i++) SizedBox(key: ValueKey(i), height: 200),
    ],
    last: const SizedBox(),
  );

  List<double> places(WidgetTester tester) => [
    for (var i = 0; i < 3; i++)
      DeckSwipe.of(tester.element(find.byKey(ValueKey(i)))).value,
  ];

  testWidgets('each card knows how far it is from the middle', (tester) async {
    await pumpZ(tester, deck());
    await tester.pump();
    expect(places(tester)[0], 0);
    expect(places(tester)[1], closeTo(-0.93, 0.1));
    expect(places(tester)[2], -1);

    await tester.fling(
      find.byType(SingleChildScrollView),
      const Offset(-80, 0),
      800,
    );
    await tester.pumpAndSettle();
    expect(places(tester)[0], closeTo(0.93, 0.1));
    expect(places(tester)[1], closeTo(0, 0.001));
    expect(places(tester)[2], closeTo(-1, 0.1));
  });

  testWidgets('with reduced motion nothing moves', (tester) async {
    await pumpZ(tester, deck(), calm: true);
    await tester.pump();
    expect(places(tester), [0, 0, 0]);
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(-150, 0),
    );
    expect(places(tester), [0, 0, 0]);
    await tester.pumpAndSettle();
  });

  testWidgets('a card outside of a deck stands still', (tester) async {
    await pumpZ(tester, const SizedBox(key: ValueKey(0)));
    expect(
      DeckSwipe.of(tester.element(find.byKey(const ValueKey(0)))).value,
      0,
    );
  });
}
