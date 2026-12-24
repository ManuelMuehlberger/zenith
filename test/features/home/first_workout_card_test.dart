import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/features/home/first_workout_card.dart';

import '../../helpers/redesign_checks.dart';
import 'home_harness.dart';

void main() {
  testWidgets('it creates a workout', (tester) async {
    var created = 0;
    final stores = sample(SampleVariant.empty);
    await pumpPart(
      tester,
      FirstWorkoutCard(plans: stores.plans, onCreate: () => created++),
    );
    await tester.tap(find.text('Create workout'));

    expect(created, 1);
    await expectAccessibleTargets(tester);
  });

  testWidgets('a ready-made plan is added from a sheet', (tester) async {
    final stores = sample(SampleVariant.empty);
    await pumpPart(
      tester,
      FirstWorkoutCard(plans: stores.plans, onCreate: () {}),
    );
    await tester.tap(find.text('See ready-made workouts'));
    await tester.pumpAndSettle();
    await expectAccessibleTargets(tester);
    await tester.tap(find.text('Full body'));
    await tester.pumpAndSettle();

    expect(stores.plans.plans, isNotEmpty);
    expect(find.text('Upper, lower'), findsNothing);
  });

  testWidgets('a failure shows a note', (tester) async {
    final stores = sample(SampleVariant.failing);
    await pumpPart(
      tester,
      FirstWorkoutCard(plans: stores.plans, onCreate: () {}),
    );
    await tester.tap(find.text('See ready-made workouts'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Full body'));
    await tester.pumpAndSettle();

    expect(find.text("Couldn't add the workouts"), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
  });
}
