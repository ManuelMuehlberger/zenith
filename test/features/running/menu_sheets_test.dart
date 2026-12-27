import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_session_store.dart';
import 'package:zenith/dev/sample_stores.dart';

import 'running_harness.dart';

Future<void> _removeAll(Running page) async {
  for (final _ in [...page.workout.exercises]) {
    await page.tap('Exercise options');
    await page.tap('Remove from today');
  }
}

void main() {
  testWidgets('switches out in the middle and keeps the logged sets', (
    tester,
  ) async {
    final page = await Running.pump(tester);
    final old = page.named('Overhead press').exercise;
    final other = page.stores.exercises
        .closestTo(old.id)
        .firstWhere(
          (e) => page.workout.exercises.every((x) => x.exercise != e),
        );

    await page.tap('Exercise options');
    await page.tap('Switch out for');
    expect(find.text('Closest to Overhead press'), findsOneWidget);
    await tester.tap(find.text(other.name).first);
    await tester.pumpAndSettle();

    final names = [for (final e in page.workout.exercises) e.exercise.name];
    expect(names.indexOf(other.name), names.indexOf('Overhead press') + 1);
    expect(page.logged('Overhead press'), hasLength(1));
    expect(page.openName, other.name);
    final made =
        (page.stores.session as SampleSessionStore).data.switches.single;
    expect((made.from, made.to), (old.id, other.id));
  });

  testWidgets('leaving the picker changes nothing', (tester) async {
    final page = await Running.pump(tester);
    final before = [for (final e in page.workout.exercises) e.id];

    await page.tap('Exercise options');
    await page.tap('Switch out for');
    await page.tap('Back');

    expect([for (final e in page.workout.exercises) e.id], before);
    expect((page.stores.session as SampleSessionStore).data.switches, isEmpty);
  });

  testWidgets('removes the only exercise, and undo brings it back', (
    tester,
  ) async {
    final page = await Running.pump(
      tester,
      variant: SampleVariant.full,
      prepare: (stores) async {
        await stores.session.startEmpty();
        await stores.session.addExercise(catalogue(stores, 'Bench press'));
      },
    );

    await _removeAll(page);

    expect(page.workout.exercises, isEmpty);
    expect(find.text('Add exercise'), findsOneWidget);
    expect(find.text('Bench press removed'), findsOneWidget);
    await page.tap('Undo');
    expect(page.openName, 'Bench press');
    await page.expireNotes();
  });

  testWidgets('"Add exercise" of an empty workout opens the picker', (
    tester,
  ) async {
    final page = await Running.pump(
      tester,
      variant: SampleVariant.full,
      prepare: (stores) => stores.session.startEmpty(),
    );
    final first = page.stores.exercises.all.first.name;

    await page.tap('Add exercise');
    expect(find.text('Add exercises'), findsOneWidget);
    await tester.tap(find.text(first).first);
    await tester.pumpAndSettle();
    await page.tap('Add 1 exercise');

    expect(page.openName, first);
  });

  testWidgets('"Add exercise" below the exercises opens the picker', (
    tester,
  ) async {
    final page = await Running.pump(tester);

    await page.tap('Add exercise');

    expect(find.text('Add exercises'), findsOneWidget);
    expect(find.bySemanticsLabel('All exercises'), findsNothing);
    await page.tap('Back');
    expect(page.workout.exercises, hasLength(4));
  });

  testWidgets('adds a set from the options', (tester) async {
    final page = await Running.pump(tester);

    await page.tap('Exercise options');
    await page.tap('Add a set');

    expect(page.named('Overhead press').sets, hasLength(4));
  });

  testWidgets('offers no exercise that is in the workout already', (
    tester,
  ) async {
    final page = await Running.pump(tester);

    await page.tap('Exercise options');
    await page.tap('Switch out for');

    for (final exercise in page.workout.exercises) {
      expect(find.text(exercise.exercise.name), findsNothing);
    }

    // A search finds it, and it cannot be chosen.
    await tester.enterText(find.byType(TextField), 'Lateral raise');
    await tester.pumpAndSettle();
    expect(find.text('In this workout'), findsOneWidget);
    await tester.tap(find.text('Lateral raise').last);
    await tester.pumpAndSettle();
    expect(find.text('Switch out for'), findsOneWidget);
  });

  testWidgets('the options come in a fixed order', (tester) async {
    final page = await Running.pump(tester);

    await page.tap('Exercise options');

    final tops = [
      for (final text in [
        'Do later',
        'Switch out for',
        'Add a set',
        'Remove from today',
      ])
        tester.getTopLeft(find.text(text)).dy,
    ];
    expect(tops, [...tops]..sort());
    expect(find.textContaining('Swap for'), findsNothing);
  });

  testWidgets('"Do later" changes places with the next one', (tester) async {
    final page = await Running.pump(tester);

    await page.tap('Exercise options');
    await page.tap('Do later');

    final names = [for (final e in page.workout.exercises) e.exercise.name];
    expect(names.sublist(1, 3), ['Incline dumbbell', 'Overhead press']);
    expect(page.openName, 'Incline dumbbell');
  });

  testWidgets('the last exercise cannot be done later', (tester) async {
    final page = await Running.pump(tester);
    await page.tap('Lateral raise');

    await page.tap('Exercise options');

    expect(find.text('Remove from today'), findsOneWidget);
    expect(find.text('Do later'), findsNothing);
  });
}
