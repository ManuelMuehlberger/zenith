import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/data/real_stores.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/cover_spec.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/features/first_start/plan_step.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/cover.dart';
import 'package:zenith/ui/icons.dart';

import '../../helpers/contrast.dart';
import '../../helpers/dark.dart';
import '../../helpers/redesign_checks.dart';
import '../../helpers/test_database.dart';
import 'first_start_harness.dart';

final next = WorkoutPlan(
  id: 'next',
  name: '',
  style: CoverStyle.horizon,
  color: CoverColor.values.last,
);

void main() {
  useTestDatabase();

  testWidgets('shows the covers the ready-made workouts will get', (
    tester,
  ) async {
    for (final starter in StarterPlan.values) {
      late List<WorkoutPlan> plans;
      late WorkoutPlan draft;
      await tester.runAsync(() async {
        final stores = realStores(now: DateTime.now);
        await stores.load();
        for (final plan in stores.plans.plans) {
          await stores.plans.deletePlan(plan.id);
        }
        draft = stores.plans.draftPlan();
        await stores.plans.addStarter(starter);
        plans = stores.plans.plans;
        stores.dispose();
      });

      await pumpZ(
        tester,
        scrolling(PlanStep(next: draft, selected: null, onSelected: (_) {})),
      );

      final shown = tester
          .widget<WorkoutCover>(find.byType(WorkoutCover).at(starter.index))
          .spec;
      final real = plans.first.cover;
      expect((shown.style, shown.color), (real.style, real.color));
      expect(
        [for (final e in shown.exercises) (e.family, e.sets, e.firstReps)],
        [for (final e in real.exercises) (e.family, e.sets, e.firstReps)],
        reason: '$starter',
      );
    }
  });

  testWidgets('picks one way to start', (tester) async {
    StarterPlan? picked;
    await pumpZ(
      tester,
      StatefulBuilder(
        builder: (context, setState) => scrolling(
          PlanStep(
            next: next,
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
      scrolling(PlanStep(next: next, selected: null, onSelected: (_) {})),
    );
  });

  testWidgets('the plus stands on a square lighter than a dark card', (
    tester,
  ) async {
    await pumpZ(
      tester,
      inDark(
        scrolling(PlanStep(next: next, selected: null, onSelected: (_) {})),
      ),
    );

    final plus = find.byWidgetPredicate(
      (w) => w is ZGlyph && w.icon == ZIcon.add,
    );
    final ground = groundsOf(tester, plus).single;
    expect(contrastOf(ground, ZColors.dark.card), greaterThan(1.2));
    expectTextsRead(tester, find.byType(PlanStep));
  });
}
