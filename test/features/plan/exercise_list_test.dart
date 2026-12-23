import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/features/plan/exercise_list.dart';

import 'plan_harness.dart';

List<String> _order(WorkoutPlan plan) => [
  for (final e in plan.exercises) e.exercise.name,
];

Future<void> _drag(WidgetTester tester, String name, double dy) async {
  final gesture = await tester.startGesture(
    tester.getCenter(find.bySemanticsLabel('Drag to move $name')),
  );
  for (var i = 0; i < 12; i++) {
    await gesture.moveBy(Offset(0, dy / 12));
    await tester.pump(const Duration(milliseconds: 16));
  }
  await gesture.up();
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the handle drags an exercise down and up', (tester) async {
    final stores = await pumpPlan(tester);

    await _drag(tester, 'Bench press', 150);
    expect(_order(pushDayOf(stores)), [
      'Overhead press',
      'Incline dumbbell',
      'Bench press',
      'Lateral raise',
    ]);

    await _drag(tester, 'Lateral raise', -300);
    expect(_order(pushDayOf(stores)).first, 'Lateral raise');
  });

  testWidgets('screen readers move rows up and down', (tester) async {
    final semantics = tester.ensureSemantics();
    final stores = await pumpPlan(tester);

    Future<void> act(String name, String action) async {
      final node = tester.getSemantics(
        find.bySemanticsLabel('Drag to move $name'),
      );
      tester.platformDispatcher.onSemanticsActionEvent!(
        SemanticsActionEvent(
          type: SemanticsAction.customAction,
          nodeId: node.id,
          viewId: tester.view.viewId,
          arguments: CustomSemanticsAction.getIdentifier(
            CustomSemanticsAction(label: action),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await act('Bench press', 'Move down');
    expect(_order(pushDayOf(stores))[1], 'Bench press');
    await act('Bench press', 'Move up');
    expect(_order(pushDayOf(stores))[0], 'Bench press');
    semantics.dispose();
  });

  testWidgets('the page follows a row dragged to its edge', (tester) async {
    final stores = sampleStores();
    final controller = controllerOf(stores);
    for (var i = 0; i < 13; i++) {
      controller.addExercises(['bench-press', 'front-squat']);
    }
    await controller.flush();
    expect(pushDayOf(stores).exercises, hasLength(30));
    final first = pushDayOf(stores).exercises.first.id;
    await pumpPlan(tester, stores: stores);

    final handle = find.bySemanticsLabel('Drag to move Bench press').first;
    final gesture = await tester.startGesture(tester.getCenter(handle));
    await gesture.moveBy(const Offset(0, 40));
    await gesture.moveTo(const Offset(350, 830));
    for (var i = 0; i < 120; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await gesture.up();
    await tester.pumpAndSettle();

    final at = pushDayOf(stores).exercises.indexWhere((e) => e.id == first);
    expect(at, greaterThan(10));
    final page = Scrollable.of(tester.element(find.byType(ExerciseList)));
    expect(page.position.pixels, greaterThan(0));
  });
}
