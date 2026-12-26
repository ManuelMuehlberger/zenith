import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/first_start/goal_step.dart';
import 'package:zenith/theme/palettes.dart';

import '../../helpers/dark.dart';
import '../../helpers/redesign_checks.dart';
import 'first_start_harness.dart';

Widget _step([int goal = 3]) => StatefulBuilder(
  builder: (context, setState) => scrolling(
    GoalStep(goal: goal, onChanged: (value) => setState(() => goal = value)),
  ),
);

void main() {
  testWidgets('a tap on a disc sets the goal', (tester) async {
    await pumpZ(tester, _step());

    await tap(tester, '1 workout a week');

    expect(find.text('1'), findsOneWidget);
    expect(find.text('workout a week'), findsOneWidget);
    await expectAccessibleTargets(tester);
  });

  testWidgets('the discs wrap where seven do not fit', (tester) async {
    await pumpZ(tester, _step(7), size: const Size(320, 700));

    expect(tester.takeException(), isNull);
    await expectAccessibleTargets(tester);
  });

  testWidgets('fits large text', (tester) async {
    await expectFitsLargeText(tester, _step());
  });

  testWidgets('a disc casts the black shadow of dark', (tester) async {
    await pumpZ(tester, inDark(_step(1)));

    final cast = ZArt.dark.shadows.medal.single;
    expect(
      find
          .descendant(of: find.byType(Wrap), matching: find.byType(CustomPaint))
          .first,
      paints..circle(color: cast.color),
    );
  });
}
