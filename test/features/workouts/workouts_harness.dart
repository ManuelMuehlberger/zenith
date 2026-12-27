import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/stores.dart';
import 'package:zenith/features/workouts/carriable.dart';
import 'package:zenith/features/workouts/workouts_page.dart';

import '../../helpers/redesign_checks.dart';

SampleStores sampleStores([SampleVariant variant = SampleVariant.full]) =>
    SampleStores(variant: variant, now: () => DateTime(2026, 12, 22, 18));

/// Stores a workout with a copy of the exercises of Push day.
Future<WorkoutPlan> addPlan(
  SampleStores stores,
  String name, {
  String? folderId,
}) async {
  final draft = stores.plans.draftPlan(folderId: folderId);
  final plan = WorkoutPlan(
    id: draft.id,
    name: name,
    style: draft.style,
    color: draft.color,
    folderId: folderId,
    exercises: sampleStores().plans.plans.first.exercises,
  );
  await stores.plans.savePlan(plan);
  return plan;
}

Future<AppStores> pumpWorkouts(
  WidgetTester tester, {
  AppStores? stores,
  Size size = referenceSize,
  double textScale = 1,
  bool calm = false,
}) async {
  final shown = stores ?? sampleStores();
  await pumpZ(
    tester,
    const WorkoutsPage(),
    stores: shown,
    size: size,
    textScale: textScale,
    calm: calm,
  );
  await tester.pumpAndSettle();
  return shown;
}

Finder control(String label) => find.bySemanticsLabel(label);

/// Taps the control that is read out as [label].
Future<void> tap(WidgetTester tester, String label) async {
  // Scrolling to a control that shows already would move it under the pile.
  if (control(label).hitTestable().evaluate().isEmpty) {
    await tester.ensureVisible(control(label).first);
    await tester.pumpAndSettle();
  }
  await tester.tap(control(label).first);
  await tester.pumpAndSettle();
}

Future<void> scrollBy(WidgetTester tester, double offset) async {
  final position = tester
      .state<ScrollableState>(find.byType(Scrollable).first)
      .position;
  position.jumpTo(position.pixels + offset);
  await tester.pumpAndSettle();
}

/// Holds the control that is read out as [label] until it is lifted.
/// With [edge] it is held at its upper edge, which other cards do not cover.
Future<TestGesture> lift(
  WidgetTester tester,
  String label, {
  bool edge = false,
}) async {
  final box = tester.getRect(control(label).first);
  final finger = await tester.startGesture(
    edge ? box.topCenter + const Offset(0, 4) : box.center,
  );
  await tester.pump(const Duration(milliseconds: 360));
  await tester.pump();
  await tester.pumpAndSettle();
  return finger;
}

/// Moves the finger there in small steps, as a hand does.
Future<void> carryTo(
  WidgetTester tester,
  TestGesture finger,
  Offset to, {
  Offset? from,
}) async {
  final start =
      from ??
      tester.getCenter(
        find
            .descendant(
              of: find.byType(CarriedCard),
              matching: find.byType(AnimatedSlide),
            )
            .first,
      );
  for (var step = 1; step <= 10; step++) {
    await finger.moveTo(Offset.lerp(start, to, step / 10)!);
    await tester.pump(const Duration(milliseconds: 16));
  }
  // Shorter than a folder takes to open.
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> letGo(WidgetTester tester, TestGesture finger) async {
  await finger.up();
  await tester.pumpAndSettle();
}

/// The names outside of folders, and in each folder, as they are stored.
Map<String, List<String>> placesOf(AppStores stores) => {
  '': [
    for (final plan in stores.plans.plans)
      if (plan.folderId == null) plan.name,
  ],
  for (final folder in stores.plans.folders)
    folder.name: [
      for (final plan in stores.plans.plans)
        if (plan.folderId == folder.id) plan.name,
    ],
};

/// Waits until a note has gone, so that its timer does not outlive the test.
Future<void> endNotes(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 6));
  await tester.pumpAndSettle();
}
