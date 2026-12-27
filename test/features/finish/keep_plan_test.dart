import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/finish/finish_data.dart';
import 'package:zenith/features/finish/keep_plan.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/plan.dart';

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
  test('two logged rides can bookend a saved workout', () async {
    final stores = SampleStores();
    final session = stores.session;
    final plan = stores.plans.plans.firstWhere((p) => p.id == 'push-day');
    final bike = stores.exercises.all.firstWhere(
      (e) => e.name == 'Exercise bike',
    );
    await session.start(plan);
    await session.addExercise(bike);
    final first = session.current!.exercises.last.id;
    await session.moveExercise(first, 0);
    const ride = SetEntry.cardio(seconds: 300, level: 4);
    await session.logSet(first, ride);
    await session.addExercise(bike);
    final last = session.current!.exercises.last.id;
    expect(FinishData.read(stores)!.keep!.changes.single.sessionId, first);
    await session.logSet(last, ride);
    final keep = FinishData.read(stores)!.keep!;
    expect(keep.changes.map((c) => c.sessionId), [first, last]);
    final keys = {for (final change in keep.changes) change.key};
    expect(keys, hasLength(2));
    final before = pushDay(stores);
    await keepInPlan(stores.plans, keep, keys);
    final saved = pushDay(stores);
    expect(saved.first.$1, bike.name);
    expect(saved.last.$1, bike.name);
    expect(saved.sublist(1, saved.length - 1), before);
  });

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
