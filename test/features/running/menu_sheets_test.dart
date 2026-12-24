import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/dev/sample_stores.dart';

import 'running_harness.dart';

Future<void> _removeAll(Running page) async {
  for (final _ in [...page.workout.exercises]) {
    await page.tap('Exercise options');
    await page.tap('Remove from today');
  }
}

void main() {
  testWidgets('swaps in the middle and keeps the logged sets', (tester) async {
    final page = await Running.pump(tester);
    final other = page.stores.exercises
        .alternativesFor(page.named('Overhead press').exercise.id)
        .first
        .name;

    await page.tap('Exercise options');
    await page.tap('Swap for $other');

    final names = [for (final e in page.workout.exercises) e.exercise.name];
    expect(names.indexOf(other), names.indexOf('Overhead press') + 1);
    expect(page.logged('Overhead press'), hasLength(1));
    expect(page.openName, other);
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

  testWidgets('adds an exercise to an empty workout', (tester) async {
    final page = await Running.pump(
      tester,
      variant: SampleVariant.full,
      prepare: (stores) => stores.session.startEmpty(),
    );
    final first = page.stores.exercises.all.first.name;

    await page.tap('Add exercise');
    await page.tap(first);

    expect(page.openName, first);
  });

  testWidgets('offers five exercises and the picker', (tester) async {
    final page = await Running.pump(tester);

    await page.tap('Add exercise');
    expect(find.bySemanticsLabel('All exercises'), findsOneWidget);
    await page.tap('All exercises');

    expect(find.text('Add exercises'), findsOneWidget);
    await page.tap('Back');
    expect(page.workout.exercises, hasLength(4));
  });

  testWidgets('adds a set from the options', (tester) async {
    final page = await Running.pump(tester);

    await page.tap('Exercise options');
    await page.tap('Add a set');

    expect(page.named('Overhead press').sets, hasLength(4));
  });

  testWidgets('does not offer to swap for what is in the workout already', (
    tester,
  ) async {
    final page = await Running.pump(tester);

    await page.tap('Exercise options');

    expect(find.text('Swap for Face pull'), findsOneWidget);
    expect(find.text('Swap for Lateral raise'), findsNothing);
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

  testWidgets('offers no exercise that is already in the workout', (
    tester,
  ) async {
    final page = await Running.pump(tester);

    await page.tap('Exercise options');

    final inWorkout = [for (final e in page.workout.exercises) e.exercise.name];
    for (final name in inWorkout) {
      expect(find.text('Swap for $name'), findsNothing);
    }
    expect(find.textContaining('Swap for'), findsWidgets);
  });
}
