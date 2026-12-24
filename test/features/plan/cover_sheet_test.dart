import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/ui/cover.dart';

import '../../helpers/redesign_checks.dart';
import 'plan_harness.dart';

void main() {
  testWidgets('chooses a style and a colour', (tester) async {
    final stores = await pumpPlan(tester);
    await tap(tester, 'Change cover, now Mosaic');

    final choices = tester
        .widgetList<WorkoutCover>(find.byType(WorkoutCover))
        .where((cover) => cover.size == 76);
    expect([for (final cover in choices) cover.corner], [16, 16, 16, 16]);
    await tap(tester, 'Bloom');
    await tap(tester, 'night');

    final plan = pushDayOf(stores);
    expect((plan.style, plan.color), (CoverStyle.bloom, CoverColor.night));
    await tap(tester, 'Done');
    expect(find.bySemanticsLabel('Change cover, now Bloom'), findsOneWidget);
  });

  testWidgets('targets, labels and reduced motion', (tester) async {
    await pumpPlan(tester, calm: true);
    await tap(tester, 'Change cover, now Mosaic');

    expect(tester.hasRunningAnimations, isFalse);
    await expectAccessibleTargets(tester);
  });

  testWidgets('fits large text', (tester) async {
    await pumpPlan(tester, size: const Size(360, 780), textScale: 2);
    await tester.ensureVisible(
      find.bySemanticsLabel('Change cover, now Mosaic'),
    );
    await tap(tester, 'Change cover, now Mosaic');

    expect(tester.takeException(), isNull);
  });
}
