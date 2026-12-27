import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/features/running/workout_row.dart';

import 'package:zenith/theme/palettes.dart';
import '../../helpers/dark.dart';
import '../../helpers/redesign_checks.dart';
import 'running_harness.dart';

void main() {
  testWidgets('a row keeps time against its goal away from the card', (
    tester,
  ) async {
    final page = await Running.pump(
      tester,
      variant: SampleVariant.full,
      prepare: (stores) async {
        await stores.session.start(
          cardioPlan(catalogue(stores, 'Rowing machine')),
        );
        await stores.session.addExercise(catalogue(stores, 'Bench press'));
      },
    );
    await page.tap('Start');
    await page.tap('Bench press');
    await page.pass(const Duration(seconds: 43));
    expect(find.text('Active 0:43 / 10:00'), findsOneWidget);
    await page.stores.session.pauseCardio();
    await page.pass(const Duration(seconds: 7));
    expect(find.text('Paused 0:43 / 10:00'), findsOneWidget);
  });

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

  testWidgets('a resting row counts down until the break ends', (tester) async {
    final page = await Running.pump(tester, resting: true);
    await page.tap('Incline dumbbell');
    final row = find.byWidgetPredicate(
      (w) => w is WorkoutRow && w.timer != null,
    );
    expect(
      find.descendant(of: row, matching: find.text('1:12')),
      findsOneWidget,
    );
    await page.pass(const Duration(seconds: 73));
    await tester.pumpAndSettle();
    expect(row, findsNothing);
    expect(page.openName, 'Incline dumbbell');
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

    expect(find.text('8, 9, 9 reps, +12.5 kg'), findsOneWidget);
  });

  testWidgets('a lifted row has a deeper shadow in dark', (tester) async {
    final page = await Running.pump(tester);
    for (final dark in [false, true]) {
      await pumpZ(
        tester,
        SizedBox(
          height: 68,
          child: inDark(
            WorkoutRow(
              exercise: page.workout.exercises.last,
              unit: WeightUnit.kg,
              lifted: true,
              onTap: () {},
            ),
            dark: dark,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final row = tester.widget<DecoratedBox>(
        find
            .descendant(
              of: find.byType(WorkoutRow),
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
      expect(
        (row.decoration as BoxDecoration).boxShadow,
        (dark ? ShadowTones.dark : ShadowTones.light).liftedRow,
      );
      expectTextsRead(tester, find.byType(WorkoutRow));
    }
  });
}
