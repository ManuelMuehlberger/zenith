import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/running/workout_row.dart';

import '../../helpers/redesign_checks.dart';
import 'running_harness.dart';

void main() {
  testWidgets('rows say their amount, finished ones have no handle', (
    tester,
  ) async {
    await Running.pump(tester);

    expect(find.text('12, 12, 10 reps, 10 kg'), findsOneWidget);
    expect(find.text('8, 8, 8, 7 reps, 62.5 kg'), findsOneWidget);
    expect(find.bySemanticsLabel('Move Bench press'), findsNothing);
    expect(find.bySemanticsLabel('Move Lateral raise'), findsOneWidget);
    await expectAccessibleTargets(tester);
  });

  testWidgets('the handle steps with arrow keys', (tester) async {
    final steps = <int>[];
    await pumpZ(
      tester,
      MoveHandle(
        name: 'Row',
        onLift: (_) {},
        onDrag: (_) {},
        onDrop: () {},
        onStep: steps.add,
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);

    expect(steps, [-1, 1]);
  });

  testWidgets('all rows grow with the text', (tester) async {
    final page = await Running.pump(tester);
    late double usual;
    late double large;
    for (final scale in [1.0, 2.0]) {
      await pumpZ(
        tester,
        Builder(
          builder: (context) {
            final height = rowSlotHeight(context, page.workout.exercises);
            scale == 1 ? usual = height : large = height;
            return const SizedBox.shrink();
          },
        ),
        textScale: scale,
      );
    }

    expect(usual, 68);
    expect(large, greaterThan(usual));
  });

  testWidgets('a row with added weight has a plus', (tester) async {
    await Running.pump(tester, prepare: addWeightedPullUps);

    expect(find.text('8, 10, 10 reps, +12.5 kg'), findsOneWidget);
  });
}
