import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/features/plan/plan_card.dart';
import 'package:zenith/features/plan/plan_page.dart';
import 'package:zenith/theme/palettes.dart';

import '../../helpers/redesign_checks.dart';
import 'plan_harness.dart';
import 'package:zenith/domain/plan.dart';

void main() {
  testWidgets('sums up the workout and keeps the typed name', (tester) async {
    final stores = await pumpPlan(tester);

    expect(find.text('4 exercises, 13 sets\nAbout 50 min'), findsOneWidget);
    expect(find.text('Start workout'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Chest and shoulders day');
    await tester.pumpAndSettle();

    expect(pushDayOf(stores).name, 'Push day');
    await stored(tester);
    expect(pushDayOf(stores).name, 'Chest and shoulders day');
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.style!.fontSize, 22);
  });

  testWidgets('does not count warm-ups among the sets', (tester) async {
    final stores = sampleStores();
    final plan = pushDayOf(stores);
    final bench = plan.exercises.first;
    await stores.plans.savePlan(
      WorkoutPlan(
        id: plan.id,
        name: plan.name,
        style: plan.style,
        color: plan.color,
        exercises: [
          PlannedExercise(
            id: bench.id,
            exercise: bench.exercise,
            restSeconds: bench.restSeconds,
            sets: [
              bench.sets.first.copyWith(kind: SetKind.warmUp),
              ...bench.sets,
            ],
          ),
          ...plan.exercises.skip(1),
        ],
      ),
    );

    await pumpPlan(tester, stores: stores);

    expect(find.textContaining('4 exercises, 13 sets'), findsOneWidget);
  });

  testWidgets('a new workout asks for a name and exercises', (tester) async {
    await pumpPlan(
      tester,
      page: const PlanPage(),
      stores: sampleStores(SampleVariant.empty),
    );

    expect(find.text('Name it'), findsOneWidget);
    expect(find.text('No exercises yet'), findsOneWidget);
    expect(find.text('Add exercises'), findsOneWidget);
    expect(find.text('Start workout'), findsNothing);
  });

  testWidgets('takes the colour of the cover', (tester) async {
    final stores = sampleStores();
    final controller = controllerOf(stores);
    controller.setColor(CoverColor.night);

    await pumpZ(
      tester,
      PlanCard(
        controller: controller,
        onCover: () {},
        onStart: () {},
        onAdd: () {},
      ),
    );

    final meta = tester.widget<Text>(find.textContaining('4 exercises'));
    expect(meta.style!.color, CoverPalette.looks[3].sub);
  });

  testWidgets('targets, labels and reduced motion', (tester) async {
    await pumpPlan(tester, calm: true);

    expect(tester.hasRunningAnimations, isFalse);
    await expectAccessibleTargets(tester);
  });

  testWidgets('fits large text', (tester) async {
    await expectFitsLargeText(tester, pushDay, stores: sampleStores());
  });
}
