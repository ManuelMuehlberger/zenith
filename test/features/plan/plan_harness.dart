import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/later_writer.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/features/plan/plan_controller.dart';
import 'package:zenith/features/plan/plan_page.dart';

import '../../helpers/redesign_checks.dart';

SampleStores sampleStores([SampleVariant variant = SampleVariant.full]) =>
    SampleStores(variant: variant, now: () => DateTime(2026, 12, 22, 18));

const pushDay = PlanPage(planId: 'push-day');

WorkoutPlan pushDayOf(SampleStores stores) =>
    stores.plans.plans.firstWhere((plan) => plan.id == 'push-day');

/// Gives every exercise of Push day a fixed weight, so that the planned one is
/// shown and set. It is put into the data itself, not saved as a change.
void fixWeights(SampleStores stores) {
  final plans = stores.data.plans;
  final at = plans.indexWhere((plan) => plan.id == 'push-day');
  if (at < 0) return;
  final plan = plans[at];
  plans[at] = WorkoutPlan(
    id: plan.id,
    name: plan.name,
    style: plan.style,
    color: plan.color,
    coverImage: plan.coverImage,
    folderId: plan.folderId,
    lastDone: plan.lastDone,
    exercises: [
      for (final exercise in plan.exercises)
        exercise.copyWith(way: WeightWay.fixed),
    ],
  );
}

/// Waits until what was changed in small steps is stored.
Future<void> stored(WidgetTester tester) async {
  await tester.pump(LaterWriter.pause);
  await tester.pumpAndSettle();
}

/// A controller on [stores], disposed with the test.
PlanController controllerOf(
  SampleStores stores, {
  String? planId = 'push-day',
  VoidCallback? onWriteFailed,
}) {
  final controller = PlanController(
    store: stores.plans,
    exercises: stores.exercises,
    planId: planId,
    onWriteFailed: onWriteFailed,
  );
  addTearDown(controller.dispose);
  return controller;
}

/// Lets weights show in pounds.
Future<void> usePounds(SampleStores stores) =>
    stores.profile.save(const Profile(name: 'Alex', unit: WeightUnit.lb));

/// Shows [page] on top of another one, so that it can be left.
Future<SampleStores> pumpPlan(
  WidgetTester tester, {
  PlanPage page = pushDay,
  SampleStores? stores,
  Size size = referenceSize,
  double textScale = 1,
  bool calm = false,
  bool fixed = true,
}) async {
  final shown = stores ?? sampleStores();
  if (fixed) fixWeights(shown);
  await pumpZ(
    tester,
    const SizedBox(key: Key('start')),
    stores: shown,
    size: size,
    textScale: textScale,
    calm: calm,
  );
  unawaited(
    Navigator.of(
      tester.element(find.byKey(const Key('start'))),
    ).push<void>(MaterialPageRoute(builder: (_) => page)),
  );
  await tester.pumpAndSettle();
  return shown;
}

/// Taps the control that is read out as [label].
Future<void> tap(WidgetTester tester, String label) async {
  await tester.tap(find.bySemanticsLabel(label).first);
  await tester.pumpAndSettle();
  await stored(tester);
}

Future<void> openBench(WidgetTester tester) =>
    tap(tester, 'Bench press, 4 × 8, 62.5 kg');

/// Closes a sheet by a tap outside of it.
Future<void> closeSheet(WidgetTester tester) async {
  await tester.tapAt(const Offset(20, 20));
  await tester.pumpAndSettle();
}

/// Waits until a note has gone, so that its timer does not outlive the test.
Future<void> endNotes(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 6));
  await tester.pumpAndSettle();
}
