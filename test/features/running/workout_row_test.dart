import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/features/running/card_shell.dart';
import 'package:zenith/features/running/cardio_face.dart';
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
    expect(find.text('0:43 of 10:00'), findsOneWidget);
    await page.stores.session.pauseCardio();
    await page.pass(const Duration(seconds: 7));
    expect(find.text('Paused, 0:43 of 10:00'), findsOneWidget);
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

  testWidgets('a row with some sets logged has a dot for each', (tester) async {
    final page = await Running.pump(tester);
    final semantics = tester.ensureSemantics();
    await page.tap('Lateral raise');

    // None for a finished one or an untouched one.
    final dots = tester.widget<SetDots>(find.byType(SetDots));
    expect((dots.done, dots.total), (1, 3));
    expect(
      tester.getSemantics(find.bySemanticsLabel('Overhead press')).value,
      endsWith(', 1 of 3 done'),
    );
    semantics.dispose();
  });

  testWidgets('a resting row has no dots', (tester) async {
    final page = await Running.pump(tester, resting: true);
    await page.tap('Lateral raise');

    expect(find.byType(SetDots), findsNothing);
  });

  for (final (sets, even, dotted) in [
    (8, true, true),
    (8, false, false),
    (12, true, false),
  ]) {
    testWidgets('$sets sets, even $even, narrow with large text', (
      tester,
    ) async {
      final page = await Running.pump(
        tester,
        size: const Size(360, 800),
        textScale: 2,
        prepare: (stores) async {
          final press = stores.session.current!.exercises[1];
          for (var i = press.sets.length; i < sets; i++) {
            await stores.session.addSet(press.id);
          }
          if (!even) return;
          const entry = SetEntry.strength(reps: 10, kg: 40);
          final now = stores.session.current!.exercises[1].sets;
          await stores.session.correctSet(press.id, now.first.id, entry);
          for (final set in now.skip(1)) {
            await stores.session.changeSet(press.id, set.id, entry);
          }
        },
      );
      // Overhead press is then the row right above the card.
      await page.stores.session.selectExercise(
        page.named('Incline dumbbell').id,
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final row = find.byWidgetPredicate(
        (w) => w is WorkoutRow && w.exercise.exercise.name == 'Overhead press',
      );
      Finder inRow(Finder of) => find.descendant(of: row, matching: of);
      if (dotted) {
        final dots = tester.getRect(inRow(find.byType(SetDots)));
        expect(dots.width, 13.0 * sets - 4);
        expect(dots.right, lessThan(tester.getRect(row).right - 48));
      } else {
        expect(inRow(find.byType(SetDots)), findsNothing);
        expect(inRow(find.text('1 of $sets done')), findsOneWidget);
      }
    });
  }

  testWidgets('a closed row with a clock is tall, dark and has the lines', (
    tester,
  ) async {
    final page = await Running.pump(
      tester,
      prepare: (stores) async {
        await stores.session.addExercise(catalogue(stores, 'Rowing machine'));
      },
    );
    final row = find.byWidgetPredicate(
      (w) => w is WorkoutRow && w.exercise.exercise.name == 'Rowing machine',
    );
    final lines = find.descendant(
      of: row,
      matching: find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is CardioTicks,
      ),
    );
    expect(tester.getSize(row).height, 68);

    final id = page.named('Rowing machine').id;
    await page.stores.session.startCardio(id);
    await tester.pumpAndSettle();

    // 104, and 4 above and below it.
    expect(tester.getSize(row).height, 112);
    final ticks = tester.getRect(lines);
    expect(ticks.height, 28);
    expect(tester.getRect(row).bottom - ticks.bottom, 14 + 4);
    await expectAccessibleTargets(tester);
    expectTextsRead(tester, row);

    // In the card its row is as short as any.
    await page.tap('Rowing machine');
    expect(tester.getSize(row).height, 68);
    expect(lines, findsNothing);

    await page.stores.session.pauseCardio();
    await page.stores.session.selectExercise(page.named('Overhead press').id);
    await tester.pumpAndSettle();
    expect(tester.getSize(row).height, 112);
  });

  testWidgets('a closed row with the break names the next set', (tester) async {
    final page = await Running.pump(tester, resting: true);
    await page.tap('Incline dumbbell');
    final row = find.byWidgetPredicate(
      (w) => w is WorkoutRow && w.rest != null,
    );

    expect(
      find.descendant(of: row, matching: find.text('Set 2 of 3, 40 kg × 7')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: row, matching: find.byType(RestFill)),
      findsOneWidget,
    );
    expect(tester.getSize(row).height, 68);
    expectTextsRead(tester, row);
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

    expect(find.text('3 × 8, +12.5 kg'), findsOneWidget);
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
              height: 60,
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
