import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/features/first_start/plan_step.dart';
import 'package:zenith/ui/cover.dart';

import '../../helpers/redesign_checks.dart';
import 'first_start_harness.dart';

void main() {
  testWidgets('picks one way to start', (tester) async {
    StarterPlan? picked;
    await pumpZ(
      tester,
      StatefulBuilder(
        builder: (context, setState) => scrolling(
          PlanStep(
            selected: picked,
            onSelected: (plan) => setState(() => picked = plan),
          ),
        ),
      ),
    );
    expect(find.byType(WorkoutCover), findsNWidgets(3));

    await tap(tester, 'Push, pull, legs, 3 workouts ready to use');
    expect(picked, StarterPlan.pushPullLegs);
    await tap(tester, 'Build my own, Any exercises you like');
    expect(picked, isNull);
    await expectAccessibleTargets(tester);
  });

  testWidgets('fits large text', (tester) async {
    await expectFitsLargeText(
      tester,
      scrolling(PlanStep(selected: null, onSelected: (_) {})),
    );
  });
}
