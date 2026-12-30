import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_session_store.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/features/running/card_face.dart';
import 'package:zenith/features/running/running_workout_page.dart';
import 'package:zenith/ui/controls.dart';
import 'package:zenith/ui/training/number_field.dart';

import '../../helpers/gold.dart';
import '../../helpers/redesign_checks.dart';
import 'new_best_harness.dart';
import 'running_harness.dart';

/// A press planned with two different weights.
Future<void> _twoWeights(SampleStores stores) => stores.session.start(
  WorkoutPlan(
    id: 'press',
    name: 'Press',
    style: CoverStyle.rings,
    color: CoverColor.peach,
    exercises: [
      PlannedExercise(
        id: 'press-1',
        exercise: catalogue(stores, 'Bench press'),
        restSeconds: 0,
        way: WeightWay.fixed,
        sets: const [
          SetEntry.strength(reps: 8, kg: 40),
          SetEntry.strength(reps: 6, kg: 50),
        ],
      ),
    ],
  ),
);

void main() {
  testWidgets('a finished set only needs saving while changed', (tester) async {
    final page = await Running.pump(tester);
    await page.tap('Bench press');
    final semantics = tester.ensureSemantics();
    await page.tap('Edit set 4');
    tester.semantics.increase(find.semantics.byLabel('Reps'));
    await tester.pumpAndSettle();
    await page.tap('Save set 4');
    expect(find.text('Save set 4'), findsNothing);
    semantics.dispose();
  });

  testWidgets('the card must show the open set, not all the others', (
    tester,
  ) async {
    await Running.pump(tester);

    final face = tester.widget<FaceView>(find.byType(FaceView)).face;
    expect(face.least, inExclusiveRange(face.head + face.foot, face.height));
  });

  testWidgets('logging rolls the next unfinished exercise in', (tester) async {
    final page = await Running.pump(tester);

    await page.tap('Log set 2');
    page.stores.session.skipRest();
    await tester.pumpAndSettle();
    await page.tap('Log set 3');

    expect(page.openName, 'Incline dumbbell');
  });

  testWidgets('two taps before the next frame log one set', (tester) async {
    final page = await Running.pump(tester);
    final button = find.text('Log set 2');

    await tester.tap(button);
    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(page.logged('Overhead press'), hasLength(2));
  });

  testWidgets('a logged set is corrected without a break', (tester) async {
    final page = await Running.pump(tester);
    final semantics = tester.ensureSemantics();

    await page.tap('Edit set 1');
    tester.semantics.increase(find.semantics.byLabel('Reps'));
    await tester.pumpAndSettle();
    await page.tap('Save set 1');

    expect(page.logged('Overhead press').single.reps, 9);
    expect(page.stores.session.rest, isNull);
    expect(find.text('Log set 2'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('during the cardio clock a logged set can still be corrected', (
    tester,
  ) async {
    final page = await Running.pump(
      tester,
      prepare: (stores) =>
          stores.session.addExercise(catalogue(stores, 'Rowing machine')),
    );
    final semantics = tester.ensureSemantics();
    await page.stores.session.startCardio(page.workout.exercises.last.id);
    await page.stores.session.selectExercise(page.named('Overhead press').id);
    await tester.pumpAndSettle();
    VoidCallback? press(String label) =>
        tester.widget<ZButton>(find.widgetWithText(ZButton, label)).onPressed;
    expect(press('Log set 2'), isNull);

    await page.tap('Edit set 1');
    tester.semantics.increase(find.semantics.byLabel('Reps'));
    await tester.pumpAndSettle();
    await page.tap('Save set 1');

    expect(page.logged('Overhead press').single.reps, 9);
    expect(press('Log set 2'), isNull);
    await page.stores.session.pauseCardio();
    await tester.pumpAndSettle();
    expect(press('Log set 2'), isNotNull);
    semantics.dispose();
  });

  testWidgets('an open logged set saves only after a change', (tester) async {
    final page = await Running.pump(tester);
    final semantics = tester.ensureSemantics();

    await page.tap('Edit set 1');

    expect(find.byType(ZButton), findsNothing);
    await page.tap('Edit set 1');
    expect(find.text('Log set 2'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a finished card with little room fits', (tester) async {
    final page = await Running.pump(
      tester,
      size: const Size(360, 560),
      textScale: 2,
    );
    await page.stores.session.selectExercise(page.named('Bench press').id);
    await tester.pumpAndSettle();

    expect(page.openName, 'Bench press');
    expect(tester.takeException(), isNull);
    expect(find.byType(NumberField), findsNothing);
  });

  testWidgets('sets that do not fit fold and unfold', (tester) async {
    final page = await Running.pump(
      tester,
      size: const Size(390, 640),
      prepare: (stores) async {
        final press = stores.session.current!.exercises[1];
        for (var i = 0; i < 7; i++) {
          await stores.session.addSet(press.id);
        }
        for (var i = 0; i < 3; i++) {
          await stores.session.logSet(press.id, press.sets[1].planned);
        }
      },
    );

    expect(find.text('4 sets done'), findsOneWidget);
    expect(find.textContaining('more'), findsOneWidget);
    expect(tester.getBottomLeft(find.text('Log set 5')).dy, lessThan(700));
    await page.tap('4 sets done');
    expect(find.text('4 sets done'), findsNothing);
    expect(find.bySemanticsLabel('Edit set 1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('every set of different planned weights keeps its own', (
    tester,
  ) async {
    final page = await Running.pump(
      tester,
      variant: SampleVariant.full,
      prepare: _twoWeights,
    );

    await page.tap('Log set 1');
    await page.tap('Log set 2');

    expect([for (final set in page.logged('Bench press')) set.kg], [40, 50]);
  });

  testWidgets('an empty workout asks for an exercise', (tester) async {
    await Running.pump(
      tester,
      variant: SampleVariant.full,
      prepare: (stores) => stores.session.startEmpty(),
    );

    expect(find.text('No exercises yet'), findsOneWidget);
  });

  testWidgets('weight added to the body has a plus', (tester) async {
    final page = await Running.pump(tester, prepare: addWeightedPullUps);
    await page.stores.session.selectExercise(page.named('Pull-up').id);
    await tester.pumpAndSettle();

    expect(find.text('+12.5 kg × 8'), findsWidgets);
  });

  testWidgets('has no button while a sheet is open', (tester) async {
    final page = await Running.pump(tester);

    await page.tap('Reps');
    expect(find.textContaining('Log set'), findsNothing);
    await page.tap('10 reps');

    expect(find.text('Log set 2'), findsOneWidget);
  });

  testWidgets('a long name with a best fits 200% text', (tester) async {
    await Running.pump(
      tester,
      size: const Size(360, 800),
      textScale: 2,
      prepare: startPushDay,
    );

    expect(tester.takeException(), isNull);
  });

  testWidgets('the set of a great jump says how far it went', (tester) async {
    final stores = SampleStores(
      variant: SampleVariant.running,
      now: () => DateTime(2026, 12, 22, 18),
    );
    greatJump((stores.session as SampleSessionStore).data);
    await pumpZ(tester, const RunningWorkoutPage(), stores: stores);
    await tester.pumpAndSettle();

    expect(find.text('+9% in 6 weeks'), findsOneWidget);
  });

  testWidgets('the circle of the open set changes its kind', (tester) async {
    final page = await Running.pump(tester);
    final semantics = tester.ensureSemantics();

    await page.tap('Set 2, change the kind of set');
    await page.tap('Warm-up, does not count');

    expect(
      [for (final set in page.named('Overhead press').sets) set.kind],
      [SetKind.normal, SetKind.warmUp, SetKind.normal],
    );
    expect(
      find.bySemanticsLabel('Warm-up, change the kind of set'),
      findsOneWidget,
    );
    expect(find.text('Log warm-up'), findsOneWidget);
    expect(find.textContaining('Goal'), findsNothing);

    await page.tap('Log warm-up');
    page.stores.session.skipRest();
    await tester.pumpAndSettle();

    // The set after it is the second normal one.
    expect(find.text('Log set 2'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a wind-down is said, and fits large text', (tester) async {
    final page = await Running.pump(
      tester,
      size: const Size(320, 700),
      textScale: 2,
    );

    await page.tap('Set 2, change the kind of set');
    await page.tap('Wind-down, counts as volume only');

    expect(tester.takeException(), isNull);
    expect(find.text('Log wind-down'), findsOneWidget);
  });

  testWidgets('a climbing exercise names its range as the goal', (
    tester,
  ) async {
    final stores = SampleStores(now: () => DateTime(2026, 12, 22, 18));
    final plan = stores.plans.plans.first;
    await stores.session.start(
      WorkoutPlan(
        id: plan.id,
        name: plan.name,
        style: plan.style,
        color: plan.color,
        exercises: [
          plan.exercises.first.copyWith(way: WeightWay.climbs, topReps: 12),
        ],
      ),
    );

    await pumpZ(tester, const RunningWorkoutPage(), stores: stores);
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Goal 8 to 12 reps', findRichText: true),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel(RegExp('8 to 12 reps')), findsWidgets);
  });

  testWidgets('a goal names the reps entered ahead, no range', (tester) async {
    final page = await Running.pump(
      tester,
      prepare: (stores) async {
        final press = stores.session.current!.exercises[1];
        await stores.session.changeSet(
          press.id,
          press.sets[2].id,
          const SetEntry.strength(reps: 11, kg: 40),
        );
      },
    );
    final semantics = tester.ensureSemantics();

    await page.tap('Log set 2');
    page.stores.session.skipRest();
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Goal 40 kg × 11', findRichText: true),
      findsOneWidget,
    );
    semantics.dispose();
  });
}
