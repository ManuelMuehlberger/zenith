import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/dumbbells.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/wording.dart';
import 'package:zenith/features/history/past_workout_controller.dart';
import 'package:zenith/features/history/sets_sheet.dart';
import 'package:zenith/domain/history.dart';

import '../../helpers/redesign_checks.dart';
import 'history_harness.dart';

Future<PastWorkoutController> _open(
  WidgetTester tester,
  SampleStores stores,
  String id, {
  WeightUnit unit = WeightUnit.kg,
  double textScale = 1,
  Size size = referenceSize,
  int highestLevel = 20,
}) async {
  final controller = controllerOf(stores, id);
  addTearDown(controller.dispose);
  await pumpOpener(
    tester,
    (context) => showSetsSheet(
      context,
      controller,
      pastExerciseId: controller.workout!.exercises.first.id,
      unit: unit,
      highestLevel: highestLevel,
    ),
    textScale: textScale,
    size: size,
  );
  return controller;
}

List<SetEntry> _bench(SampleStores stores, String id) =>
    stored(stores, id).exercises.first.sets;

void main() {
  testWidgets('corrects reps and weight at once', (tester) async {
    final stores = sampleStores();
    final id = december(stores, 16).id;
    await _open(tester, stores, id);

    await step(tester, 'More', 'Set 1, 8 reps');
    await step(tester, 'Less', 'Set 2, 60 kg');

    expect(_bench(stores, id)[0].reps, 9);
    expect(_bench(stores, id)[1].kg, 57.5);
  });

  testWidgets('offers undo after the sheet is closed', (tester) async {
    final stores = sampleStores();
    final id = december(stores, 16).id;
    await _open(tester, stores, id);
    final before = _bench(stores, id).first.reps;
    await step(tester, 'More', 'Set 1, 8 reps');

    await tap(tester, 'Done');
    final name = stored(stores, id).exercises.first.exercise.name;
    expect(find.text('$name changed'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();

    expect(_bench(stores, id).first.reps, before);
  });

  testWidgets('a screen reader hears fewer reps, but less weight', (
    tester,
  ) async {
    final stores = sampleStores();
    await _open(tester, stores, december(stores, 16).id);

    expect(stepper('Fewer', 'Set 1, 8 reps'), findsOneWidget);
    expect(stepper('Less', 'Set 1, 8 reps'), findsNothing);
    expect(stepper('Less', 'Set 2, 60 kg'), findsOneWidget);
  });

  testWidgets('a dumbbell goes through the sizes of the gym', (tester) async {
    final stores = sampleStores();
    final workout = stores.history.workouts.firstWhere(
      (w) => w.exercises.any((e) => e.exercise.equipment == Equipment.dumbbell),
    );
    final done = workout.exercises.firstWhere(
      (e) => e.exercise.equipment == Equipment.dumbbell,
    );
    final controller = controllerOf(stores, workout.id);
    addTearDown(controller.dispose);
    final kg = done.sets.first.kg;
    await pumpOpener(
      tester,
      (context) => showSetsSheet(
        context,
        controller,
        pastExerciseId: done.id,
        unit: WeightUnit.kg,
        dumbbells: Dumbbells.usual(WeightUnit.kg).withOwn(kg + .5),
      ),
    );

    await step(tester, 'More', 'Set 1, ${weightText(kg, WeightUnit.kg)}');

    final sets = stored(
      stores,
      workout.id,
    ).exercises.firstWhere((e) => e.id == done.id).sets;
    expect(sets.first.kg, kg + .5);
  });

  testWidgets('steps in lb', (tester) async {
    final stores = sampleStores();
    final id = december(stores, 16).id;
    await _open(tester, stores, id, unit: WeightUnit.lb);

    await step(tester, 'More', 'Set 1, 132.5 lb');
    await step(tester, 'Less', 'Set 2, 132.5 lb');

    expect(_bench(stores, id)[0].kg, closeTo(135 * 0.45359237, 1e-9));
    expect(_bench(stores, id)[1].kg, closeTo(130 * 0.45359237, 1e-9));
    expect(_bench(stores, id)[2].kg, 60);
  });

  testWidgets('looking at sets in lb changes nothing', (tester) async {
    final stores = sampleStores();
    final id = december(stores, 16).id;
    await _open(tester, stores, id, unit: WeightUnit.lb);

    await tap(tester, 'Done');

    expect(_bench(stores, id).map((set) => set.kg), everyElement(60));
  });

  testWidgets('adds and removes a set, down to one', (tester) async {
    final stores = sampleStores();
    final id = december(stores, 16).id;
    await _open(tester, stores, id);

    await tap(tester, 'Add set');
    expect(_bench(stores, id), hasLength(5));

    for (var i = 0; i < 6; i++) {
      await tap(tester, 'Remove last set');
    }
    expect(_bench(stores, id), hasLength(1));
  });

  testWidgets('Done, back and leaving keep the last value', (tester) async {
    final stores = sampleStores();
    final id = december(stores, 16).id;
    final controller = await _open(tester, stores, id);

    await tester.tap(stepper('More', 'Set 1, 8 reps'));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('Done'), findsNothing);
    expect(_bench(stores, id)[0].reps, 9);
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tap(tester, 'Done');
    expect(find.text('Done'), findsNothing);
    expect(controller.workout!.exercises.first.sets[0].reps, 9);
  });

  testWidgets('cardio changes time and level', (tester) async {
    final stores = sampleStores();
    add(stores, id: 'run', at: sampleDay, exercises: [cardio()]);
    await _open(tester, stores, 'run');

    await step(tester, 'More', 'Set 1, 10:00');
    await step(tester, 'More', 'Set 1, level 5');

    final set = stored(stores, 'run').exercises.single.sets.single;
    expect((set.seconds, set.level), (660, 6));
  });

  testWidgets('the level ends at the highest of the gym', (tester) async {
    final stores = sampleStores();
    add(stores, id: 'run', at: sampleDay, exercises: [cardio()]);
    await _open(tester, stores, 'run', highestLevel: 5);

    await step(tester, 'More', 'Set 1, level 5');

    expect(stored(stores, 'run').exercises.single.sets.single.level, 5);
  });

  testWidgets('cardio without a level has a time only and stores 0', (
    tester,
  ) async {
    final stores = sampleStores();
    add(
      stores,
      id: 'run',
      at: sampleDay,
      exercises: [cardio(logsLevel: false)],
    );
    await _open(tester, stores, 'run');
    expect(find.textContaining('level'), findsNothing);

    await step(tester, 'Less', 'Set 1, 10:00');

    final set = stored(stores, 'run').exercises.single.sets.single;
    expect((set.seconds, set.level), (540, 0));
  });

  testWidgets('has accessible targets and fits large text', (tester) async {
    final stores = sampleStores();
    await _open(tester, stores, december(stores, 16).id);
    await expectAccessibleTargets(tester);

    await _open(
      tester,
      stores,
      december(stores, 16).id,
      textScale: 2,
      size: const Size(360, 780),
    );

    expect(tester.takeException(), isNull);
  });

  testWidgets('weight added to the body has a plus', (tester) async {
    final stores = sampleStores();
    final pullUps = PastExercise(
      id: 'pulls',
      exercise: stores.exercises.all.firstWhere((e) => e.name == 'Pull-up'),
      sets: const [SetEntry.strength(reps: 8, kg: 12.5)],
    );
    add(stores, id: 'pulls', at: sampleDay, exercises: [pullUps]);

    await _open(tester, stores, 'pulls');

    expect(find.text('+12.5 kg'), findsOneWidget);
  });

  testWidgets('changes the kind of a logged set and keeps its values', (
    tester,
  ) async {
    final stores = sampleStores();
    final id = december(stores, 16).id;
    await _open(tester, stores, id);
    final before = _bench(stores, id).first;

    await tap(tester, 'Set 1, change the kind of set');
    await tap(tester, 'Warm-up, Does not count');
    await step(tester, 'More', 'Warm-up, ${before.reps} reps');

    final after = _bench(stores, id).first;
    expect(
      (after.kind, after.reps, after.kg),
      (SetKind.warmUp, before.reps + 1, before.kg),
    );
  });

  testWidgets('adds a normal set before a wind-down', (tester) async {
    final stores = sampleStores();
    final id = december(stores, 16).id;
    await _open(tester, stores, id);
    final count = _bench(stores, id).length;
    await tap(tester, 'Set $count, change the kind of set');
    await tap(tester, 'Wind-down, Counts as volume only');

    await tap(tester, 'Add set');

    expect(
      _bench(stores, id).map((set) => set.kind).toList().sublist(count - 1),
      [SetKind.normal, SetKind.windDown],
    );
  });
}
