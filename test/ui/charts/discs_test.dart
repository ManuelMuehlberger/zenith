import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/charts/discs.dart';

import '../../helpers/redesign_checks.dart';

Finder get _discs => find.descendant(
  of: find.byType(GoalDiscs),
  matching: find.byType(CustomPaint),
);

void main() {
  testWidgets('one disc per goal, dashed while open', (tester) async {
    await pumpZ(tester, const GoalDiscs(done: 2, goal: 3));

    expect(_discs, findsNWidgets(3));
    expect(tester.getSize(_discs.first), const Size(43, 43));
    expect(_discs.last, paints..arc());
    expect(find.bySemanticsLabel('2 of 3 workouts this week'), findsOneWidget);
  });

  testWidgets('more workouts than planned get their own discs', (tester) async {
    await pumpZ(tester, const GoalDiscs(done: 4, goal: 1));

    expect(_discs, findsNWidgets(4));
    expect(find.bySemanticsLabel('4 of 1 workout this week'), findsOneWidget);
  });

  testWidgets('the landing disc drops in once', (tester) async {
    await pumpZ(tester, const GoalDiscs(done: 2, goal: 3, landing: 1));
    final from = tester.getTopLeft(_discs.at(1)).dy;

    await tester.pumpAndSettle();

    expect(tester.getTopLeft(_discs.at(1)).dy - from, 70);
  });

  testWidgets('with less motion it is there at once', (tester) async {
    await expectStillWhenCalm(
      tester,
      const GoalDiscs(done: 2, goal: 3, landing: 1),
    );
    expect(
      tester.getTopLeft(_discs.at(1)).dy,
      tester.getTopLeft(_discs.first).dy,
    );
  });
}
