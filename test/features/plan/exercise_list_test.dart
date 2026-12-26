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
  await stored(tester);
}

/// The top of the row of [name].
double _top(WidgetTester tester, String name) => tester
    .getTopLeft(
      find.descendant(of: find.byType(ExerciseList), matching: find.text(name)),
    )
    .dy;

Finder _handle(String name) => find.bySemanticsLabel('Drag to move $name');

/// Grabs the row of [name] with a first move of 20, which it already follows.
Future<TestGesture> _grab(WidgetTester tester, String name) async {
  final finger = await tester.startGesture(tester.getCenter(_handle(name)));
  await finger.moveBy(const Offset(0, 20));
  await tester.pump();
  return finger;
}

Future<void> _move(WidgetTester tester, String name, String action) async {
  final node = tester.getSemantics(_handle(name));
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
  await tester.pump();
}

void main() {
  testWidgets('the dragged row follows the finger and settles', (tester) async {
    await pumpPlan(tester);
    final start = _top(tester, 'Bench press');
    final height = _top(tester, 'Overhead press') - start;

    final finger = await _grab(tester, 'Bench press');
    await finger.moveBy(const Offset(0, 10));
    await tester.pump();
    expect(_top(tester, 'Bench press'), moreOrLessEquals(start + 30));

    // Past the next row, which makes room.
    await finger.moveBy(const Offset(0, 50));
    await tester.pump();
    await tester.pump();
    expect(_top(tester, 'Bench press'), moreOrLessEquals(start + 80));
    await tester.pump(const Duration(milliseconds: 60));
    expect(_top(tester, 'Overhead press'), greaterThan(start));
    expect(_top(tester, 'Overhead press'), lessThan(start + height));
    await tester.pumpAndSettle();
    expect(_top(tester, 'Overhead press'), moreOrLessEquals(start));

    await finger.up();
    await tester.pump();
    expect(_top(tester, 'Bench press'), moreOrLessEquals(start + 80));
    await tester.pump(const Duration(milliseconds: 60));
    expect(_top(tester, 'Bench press'), lessThan(start + 80));
    expect(_top(tester, 'Bench press'), greaterThan(start + height));
    await tester.pumpAndSettle();
    expect(_top(tester, 'Bench press'), moreOrLessEquals(start + height));
  });

  testWidgets('a row that is still settling can be grabbed', (tester) async {
    await pumpPlan(tester);
    final finger = await _grab(tester, 'Bench press');
    await finger.moveBy(const Offset(0, 80));
    await tester.pumpAndSettle();
    await finger.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    final caught = _top(tester, 'Bench press');

    final again = await _grab(tester, 'Bench press');

    expect(_top(tester, 'Bench press'), moreOrLessEquals(caught + 20));
    await again.up();
    await tester.pumpAndSettle();
  });

  testWidgets('the dragged row stays inside the list', (tester) async {
    await pumpPlan(tester);
    final start = _top(tester, 'Bench press');

    final finger = await _grab(tester, 'Bench press');
    await finger.moveBy(const Offset(0, -100));
    await tester.pump();

    expect(_top(tester, 'Bench press'), moreOrLessEquals(start));
    await finger.up();
    await tester.pumpAndSettle();
  });

  testWidgets('two moves before the next frame move the row once', (
    tester,
  ) async {
    final stores = await pumpPlan(tester);
    final finger = await _grab(tester, 'Bench press');

    // A fast screen reports the finger more than once a frame.
    await finger.moveBy(const Offset(0, 60));
    await finger.moveBy(const Offset(0, 2));
    await tester.pumpAndSettle();
    await finger.up();
    await tester.pumpAndSettle();
    await stored(tester);

    expect(_order(pushDayOf(stores)).take(2), [
      'Overhead press',
      'Bench press',
    ]);
  });

  testWidgets('Move down lets both rows slide', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpPlan(tester);
    final first = _top(tester, 'Bench press');
    final second = _top(tester, 'Overhead press');

    await _move(tester, 'Bench press', 'Move down');
    await tester.pump(const Duration(milliseconds: 60));

    for (final name in ['Bench press', 'Overhead press']) {
      expect(_top(tester, name), greaterThan(first), reason: name);
      expect(_top(tester, name), lessThan(second), reason: name);
    }
    await tester.pumpAndSettle();
    expect(_top(tester, 'Bench press'), moreOrLessEquals(second));
    expect(_top(tester, 'Overhead press'), moreOrLessEquals(first));
    semantics.dispose();
  });

  testWidgets('with reduced motion nothing slides', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpPlan(tester, calm: true);
    final first = _top(tester, 'Bench press');
    final second = _top(tester, 'Overhead press');

    await _move(tester, 'Bench press', 'Move down');
    expect(_top(tester, 'Bench press'), second);
    expect(_top(tester, 'Overhead press'), first);

    final finger = await _grab(tester, 'Bench press');
    await finger.moveBy(const Offset(0, 20));
    await tester.pump();
    await finger.up();
    await tester.pump();
    expect(_top(tester, 'Bench press'), second);
    semantics.dispose();
  });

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
      await stored(tester);
    }

    await act('Bench press', 'Move down');
    expect(_order(pushDayOf(stores))[1], 'Bench press');
    await act('Bench press', 'Move up');
    expect(_order(pushDayOf(stores))[0], 'Bench press');
    semantics.dispose();
  });

  testWidgets('on a page that scrolls the handle wins at once', (tester) async {
    await pumpPlan(tester, size: const Size(390, 600));
    final page = Scrollable.of(tester.element(find.byType(ExerciseList)));
    expect(page.position.maxScrollExtent, greaterThan(0));
    final start = _top(tester, 'Bench press');

    // Less than it takes to start scrolling.
    final finger = await tester.startGesture(
      tester.getCenter(_handle('Bench press')),
    );
    await finger.moveBy(const Offset(0, 6));
    await tester.pump();
    expect(_top(tester, 'Bench press'), moreOrLessEquals(start + 6));
    await finger.moveBy(const Offset(0, 24));
    await tester.pump();
    expect(_top(tester, 'Bench press'), moreOrLessEquals(start + 30));
    expect(page.position.pixels, 0);
    await finger.up();
    await tester.pumpAndSettle();

    // Beside the handle the page scrolls as ever.
    await tester.drag(
      find.descendant(
        of: find.byType(ExerciseList),
        matching: find.text('Overhead press'),
      ),
      const Offset(0, -120),
    );
    await tester.pumpAndSettle();
    expect(page.position.pixels, greaterThan(0));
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
    await stored(tester);

    final at = pushDayOf(stores).exercises.indexWhere((e) => e.id == first);
    expect(at, greaterThan(10));
    final page = Scrollable.of(tester.element(find.byType(ExerciseList)));
    expect(page.position.pixels, greaterThan(0));
  });

  testWidgets('a row shows the weight of next time, not the planned one', (
    tester,
  ) async {
    await pumpPlan(tester, fixed: false);

    // Planned are 62.5 kg, lifted were 60.
    expect(find.text('4 × 8, 60 kg'), findsOneWidget);
    expect(find.text('4 × 8, 62.5 kg'), findsNothing);
  });
}
