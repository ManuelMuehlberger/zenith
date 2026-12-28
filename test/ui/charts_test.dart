import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/ui/charts.dart';

import '../helpers/redesign_checks.dart';

void main() {
  testWidgets('one library gives every chart', (tester) async {
    await pumpZ(
      tester,
      const Column(
        children: [GoalDiscs(done: 2, goal: 3), UsualGauge(value: 1, max: 2)],
      ),
    );

    expect(find.bySemanticsLabel('2 of 3 workouts this week'), findsOneWidget);
  });

  test('the growth rings are among them', () {
    expect(ringMuscles, hasLength(Muscle.values.length));
    expect(RingPainter.timeFor(1), RingPainter.timeFor(0));
  });
}
