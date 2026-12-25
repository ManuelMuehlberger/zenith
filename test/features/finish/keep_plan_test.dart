import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/finish/finish_data.dart';
import 'package:zenith/features/finish/keep_plan.dart';
import 'package:zenith/dev/sample_stores.dart';

import '../../helpers/redesign_checks.dart';
import 'keep_harness.dart';

Future<(SampleStores, FinishKeep)> _changed(WidgetTester tester) async {
  final stores = SampleStores(variant: SampleVariant.running);
  await changedToday()(stores);
  await pumpZ(tester, const SizedBox(), stores: stores);
  return (stores, FinishData.read(stores)!.keep!);
}

OverlayState _overlay(WidgetTester tester) =>
    tester.state<NavigatorState>(find.byType(Navigator)).overlay!;

void main() {
  testWidgets('changes only what was chosen and can be undone', (tester) async {
    final (stores, keep) = await _changed(tester);
    final before = pushDay(stores);

    final note = await keepInPlan(stores.plans, keep, {keep.changes.first.key});
    note!(_overlay(tester));
    await tester.pumpAndSettle();

    expect(pushDay(stores), [(before.first.$1, 5), ...before.skip(1)]);
    expect(find.text('Push day updated'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(pushDay(stores), before);
  });

  testWidgets('says nothing when nothing was chosen or the plan is gone', (
    tester,
  ) async {
    final (stores, keep) = await _changed(tester);
    final all = {for (final change in keep.changes) change.key};

    expect(await keepInPlan(stores.plans, keep, const {}), isNull);
    await stores.plans.deletePlan(keep.planId);
    expect(await keepInPlan(stores.plans, keep, all), isNull);
  });

  testWidgets('says when the plan could not be changed', (tester) async {
    final (_, keep) = await _changed(tester);
    final broken = SampleStores(variant: SampleVariant.failing);

    final note = await keepInPlan(broken.plans, keep, {keep.changes.first.key});
    note!(_overlay(tester));
    await tester.pumpAndSettle();

    expect(find.text("Couldn't change Push day"), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
  });
}
