import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/charts.dart';

import '../helpers/redesign_checks.dart';

void main() {
  testWidgets('one library gives every chart', (tester) async {
    await pumpZ(
      tester,
      const Column(
        children: [
          GoalDiscs(done: 2, goal: 3),
          Medal(value: '70', unit: 'kg', kind: MedalKind.record, size: 104),
          UsualGauge(value: 1, max: 2),
        ],
      ),
    );

    expect(find.bySemanticsLabel('2 of 3 workouts this week'), findsOneWidget);
    expect(find.bySemanticsLabel('70 kg'), findsOneWidget);
    expect(tester.getSize(find.byType(Medal)), const Size(104, 104));
  });
}
