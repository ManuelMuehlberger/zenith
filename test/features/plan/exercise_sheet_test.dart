import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/features/exercises/exercise_info_page.dart';
import 'package:zenith/ui/training.dart';

import '../../helpers/redesign_checks.dart';
import 'plan_harness.dart';

/// Leaves Push day with [exercise] as the app would add it.
Future<void> _only(SampleStores stores, ExerciseInfo exercise) {
  final plan = pushDayOf(stores);
  return stores.plans.savePlan(
    WorkoutPlan(
      id: plan.id,
      name: plan.name,
      style: plan.style,
      color: plan.color,
      exercises: [stores.plans.plannedFor(exercise)],
    ),
  );
}

final _weightField = find.byWidgetPredicate(
  (w) => w is NumberField && w.label == 'Weight',
);

/// Raises or lowers a slider as a screen reader does.
Future<void> step(WidgetTester tester, String label, int by) async {
  final semantics = tester.ensureSemantics();
  final slider = find.semantics.byLabel(label);
  by > 0
      ? tester.semantics.increase(slider)
      : tester.semantics.decrease(slider);
  await tester.pumpAndSettle();
  await stored(tester);
  semantics.dispose();
}

void main() {
  testWidgets('names the equipment and opens the exercise page', (
    tester,
  ) async {
    await pumpPlan(tester);
    await openBench(tester);
    expect(find.text('Barbell'), findsOneWidget);
    await tap(tester, 'Each set');

    await tap(tester, 'About Bench press');
    expect(find.byType(ExerciseInfoPage), findsOneWidget);

    Navigator.of(tester.element(find.byType(ExerciseInfoPage))).pop();
    await tester.pumpAndSettle();
    // The sheet is back as it was.
    expect(find.text('62.5 kg × 8'), findsNWidgets(4));
    expect(find.text('Barbell'), findsOneWidget);
  });

  testWidgets('a long name and body weight fit large text', (tester) async {
    final stores = sampleStores();
    await _only(
      stores,
      const ExerciseInfo(
        id: 'long',
        name: 'Dumbbell Horizontal External Shoulder Rotation',
        kind: ExerciseKind.strength,
        equipment: Equipment.bodyweight,
      ),
    );
    await pumpPlan(
      tester,
      stores: stores,
      size: const Size(360, 780),
      textScale: 2,
    );
    await tester.tap(
      find.bySemanticsLabel(RegExp('^Dumbbell Horizontal')).first,
    );
    await tester.pumpAndSettle();

    final sheet = find.byType(BottomSheet);
    final name = tester.renderObject<RenderParagraph>(
      find.descendant(
        of: sheet,
        matching: find.text('Dumbbell Horizontal External Shoulder Rotation'),
      ),
    );
    expect(name.didExceedMaxLines, isFalse);
    expect(find.text('Bodyweight'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('steps sets, reps, weight and rest', (tester) async {
    final stores = await pumpPlan(tester);
    await openBench(tester);
    PlannedExercise bench() => pushDayOf(stores).exercises.first;

    await tap(tester, 'More sets');
    await tap(tester, 'Fewer reps');
    await tap(tester, 'More weight');
    await tap(tester, 'Less rest');

    expect(bench().sets, hasLength(5));
    expect(bench().sets.map((s) => s.reps), everyElement(7));
    expect(bench().sets.map((s) => s.kg), everyElement(65));
    expect(bench().restSeconds, 105);
    expect(find.text('65 kg'), findsOneWidget);
    expect(find.text('1:45'), findsOneWidget);
  });

  testWidgets('switches between the modes and back', (tester) async {
    final stores = await pumpPlan(tester);
    await openBench(tester);
    List<SetEntry> sets() => pushDayOf(stores).exercises.first.sets;

    await tap(tester, 'Each set');
    expect(find.text('62.5 kg × 8'), findsNWidgets(4));
    // One step up for the reps of the second set.
    await tap(tester, 'Set 2, 62.5 kg × 8');
    await tester.drag(find.bySemanticsLabel('Reps').last, const Offset(0, -48));
    await stored(tester);
    expect(sets().map((s) => s.reps), [8, 9, 8, 8]);

    await tap(tester, 'Same sets');
    expect(sets().map((s) => s.reps), everyElement(8));
    expect(find.text('Reps'), findsOneWidget);

    await tap(tester, 'Each set');
    expect(find.text('62.5 kg × 8'), findsNWidgets(4));
  });

  testWidgets('a row of "Each set" says which set it is and what it starts '
      'with', (tester) async {
    await pumpPlan(tester);
    await openBench(tester);
    await tap(tester, 'Each set');

    for (var set = 1; set <= 4; set++) {
      expect(find.bySemanticsLabel('Set $set, 62.5 kg × 8'), findsOneWidget);
    }
    // Sets are added and removed one by one here.
    expect(find.bySemanticsLabel('Fewer sets'), findsNothing);
    expect(find.bySemanticsLabel('Add a set'), findsOneWidget);
  });

  testWidgets('opens in each set mode when the sets differ', (tester) async {
    await pumpPlan(tester);
    await openBench(tester);
    await tap(tester, 'Each set');
    await tap(tester, 'Set 1, 62.5 kg × 8');
    await tester.drag(find.bySemanticsLabel('Reps'), const Offset(0, -48));
    await stored(tester);
    await closeSheet(tester);

    await tap(tester, 'Bench press, 9, 8, 8, 8 reps, 62.5 kg');

    expect(find.text('Reps'), findsNothing);
  });

  testWidgets('a dumbbell goes through the sizes of the gym', (tester) async {
    final stores = sampleStores();
    final profile = stores.profile.profile!;
    await stores.profile.save(
      profile.withDumbbells(profile.dumbbells.withOwn(.5)),
    );
    final dumbbell = stores.exercises.all.firstWhere(
      (e) => e.equipment == Equipment.dumbbell,
    );
    await _only(stores, dumbbell);
    await pumpPlan(tester, stores: stores);
    await tester.tap(find.text(dumbbell.name));
    await tester.pumpAndSettle();
    double kg() => pushDayOf(stores).exercises.single.sets.first.kg;
    while (kg() > 1) {
      await tap(tester, 'Less weight');
    }

    await tap(tester, 'Less weight');
    expect(kg(), .5);
    await tap(tester, 'More weight');
    expect(kg(), 1);
  });

  testWidgets('steps in pounds', (tester) async {
    final stores = sampleStores();
    await usePounds(stores);
    await pumpPlan(tester, stores: stores);
    await tap(tester, 'Bench press, 4 × 8, 138 lb');

    await tap(tester, 'More weight');
    expect(find.text('140 lb'), findsOneWidget);
    await tap(tester, 'Less weight');

    expect(find.text('135 lb'), findsOneWidget);
    expect(
      pushDayOf(stores).exercises.first.sets.first.kg,
      closeTo(135 * 0.45359237, 1e-9),
    );
  });

  testWidgets('looking at weights in lb changes nothing', (tester) async {
    final stores = sampleStores();
    await usePounds(stores);
    await pumpPlan(tester, stores: stores);
    final before = pushDayOf(stores).exercises.first.sets;

    await tap(tester, 'Bench press, 4 × 8, 138 lb');
    await tap(tester, 'Each set');
    await closeSheet(tester);

    expect(pushDayOf(stores).exercises.first.sets, same(before));
  });

  testWidgets('ends of the range are disabled', (tester) async {
    final stores = await pumpPlan(tester);
    await openBench(tester);
    for (var i = 0; i < 8; i++) {
      await tap(tester, 'More sets');
    }

    expect(pushDayOf(stores).exercises.first.sets, hasLength(10));
  });

  testWidgets('an exercise without sets gets one', (tester) async {
    final stores = sampleStores();
    final plan = pushDayOf(stores);
    final bench = plan.exercises.first;
    await stores.plans.savePlan(
      WorkoutPlan(
        id: plan.id,
        name: plan.name,
        style: plan.style,
        color: plan.color,
        exercises: [
          PlannedExercise(
            id: bench.id,
            exercise: bench.exercise,
            sets: const [],
            restSeconds: bench.restSeconds,
          ),
        ],
      ),
    );
    await pumpPlan(tester, stores: stores);
    await tap(tester, 'Bench press, ');

    await tap(tester, 'Each set');
    await tap(tester, 'Same sets');
    await tap(tester, 'More sets');

    expect(pushDayOf(stores).exercises.single.sets.single.reps, 10);
  });

  testWidgets('cardio has a time and a level', (tester) async {
    final stores = sampleStores();
    final cardio = stores.exercises.all.firstWhere(
      (e) => e.kind == ExerciseKind.cardio,
    );
    await _only(stores, cardio);
    await pumpPlan(tester, stores: stores);
    await tap(tester, '${cardio.name}, 10 min');

    await step(tester, 'Time', 1);
    await step(tester, 'Level knob', -1);

    final set = pushDayOf(stores).exercises.single.sets.single;
    expect((set.seconds, set.level), (660, 4));
    expect(find.byType(ZMinuteStrip), findsOneWidget);
    expect(find.byType(ZLevelKnob), findsOneWidget);
    expect(find.text('Each set'), findsNothing);
    expect(find.text('Rest'), findsNothing);
    await expectAccessibleTargets(tester);
  });

  testWidgets('the knob goes up to the highest level of the gym', (
    tester,
  ) async {
    final stores = sampleStores();
    await stores.profile.save(const Profile(name: 'Alex', highestLevel: 30));
    final cardio = stores.exercises.all.firstWhere(
      (e) => e.kind == ExerciseKind.cardio,
    );
    await _only(stores, cardio);
    await pumpPlan(tester, stores: stores);
    await tap(tester, '${cardio.name}, 10 min');

    expect(tester.widget<ZLevelKnob>(find.byType(ZLevelKnob)).highest, 30);
  });

  testWidgets('cardio without a level stores none', (tester) async {
    final stores = sampleStores();
    final own = await stores.exercises.create(
      const OwnExerciseDraft(
        name: 'Stairs',
        kind: ExerciseKind.cardio,
        equipment: Equipment.machine,
        logsLevel: false,
      ),
    );
    await _only(stores, own);
    await pumpPlan(tester, stores: stores);
    await tap(tester, 'Stairs, 10 min');

    expect(find.byType(ZLevelKnob), findsNothing);
    await step(tester, 'Time', -1);

    final set = pushDayOf(stores).exercises.single.sets.single;
    expect((set.seconds, set.level), (540, 0));
  });

  testWidgets('removes an exercise and takes it back', (tester) async {
    final stores = await pumpPlan(tester);
    await openBench(tester);

    await tap(tester, 'Remove');
    expect(find.text('Bench press removed'), findsOneWidget);
    expect(pushDayOf(stores).exercises, hasLength(3));

    await tap(tester, 'Undo');
    expect(pushDayOf(stores).exercises.first.exercise.name, 'Bench press');
    await endNotes(tester);
  });

  testWidgets('without the rest timer there is no rest to set', (tester) async {
    final stores = sampleStores();
    await stores.profile.save(const Profile(name: 'Alex', restTimer: false));
    await pumpPlan(tester, stores: stores);

    await openBench(tester);

    expect(find.text('Sets'), findsOneWidget);
    expect(find.text('Rest'), findsNothing);
    expect(find.bySemanticsLabel('Less rest'), findsNothing);
  });

  testWidgets('targets, labels and reduced motion', (tester) async {
    await pumpPlan(tester, calm: true);
    await openBench(tester);

    expect(tester.hasRunningAnimations, isFalse);
    await expectAccessibleTargets(tester);
    await tap(tester, 'Each set');
    await expectAccessibleTargets(tester);
  });

  testWidgets('fits large text in both modes', (tester) async {
    await pumpPlan(tester, size: const Size(360, 780), textScale: 2);
    await openBench(tester);
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(find.text('Each set'));
    await tester.pumpAndSettle();
    await tap(tester, 'Each set');

    expect(tester.takeException(), isNull);
  });

  group('kinds of sets', () {
    List<(SetKind, int)> kinds(SampleStores stores) => [
      for (final set in pushDayOf(stores).exercises.first.sets)
        (set.kind, set.reps),
    ];

    Future<void> makeWarmUp(WidgetTester tester) async {
      await tap(tester, 'Each set');
      await tap(tester, 'Set 1, 62.5 kg × 8');
      await tap(tester, 'Warm-up, does not count');
    }

    testWidgets('are chosen in "Each set" only', (tester) async {
      final stores = await pumpPlan(tester);
      await openBench(tester);
      expect(find.bySemanticsLabel(RegExp('does not count')), findsNothing);
      expect(find.textContaining('Warm'), findsNothing);

      await makeWarmUp(tester);

      expect(kinds(stores).first, (SetKind.warmUp, 8));
      expect(find.bySemanticsLabel('Warm-up, 62.5 kg × 8'), findsOneWidget);
    });

    testWidgets('"Same sets" shows and changes the normal ones', (
      tester,
    ) async {
      final stores = await pumpPlan(tester);
      await openBench(tester);
      await makeWarmUp(tester);
      await tester.drag(find.bySemanticsLabel('Reps'), const Offset(0, -48));
      await stored(tester);
      await tap(tester, 'Same sets');
      expect(find.textContaining('Warm'), findsNothing);

      await tap(tester, 'More reps');
      await tap(tester, 'Fewer sets');

      expect(kinds(stores), [
        (SetKind.warmUp, 9),
        (SetKind.normal, 9),
        (SetKind.normal, 9),
      ]);
    });

    testWidgets('a plan with one opens on "Each set", its texts do not '
        'count it', (tester) async {
      await pumpPlan(tester);
      await openBench(tester);
      await makeWarmUp(tester);
      await closeSheet(tester);

      await tap(tester, 'Bench press, 3 × 8, 62.5 kg');

      expect(find.bySemanticsLabel('Add a set'), findsOneWidget);
    });

    testWidgets('a set is added as a normal one and removed by its bin', (
      tester,
    ) async {
      final stores = await pumpPlan(tester);
      await openBench(tester);
      await makeWarmUp(tester);

      await tap(tester, 'Add a set');
      expect(kinds(stores), hasLength(5));
      expect(kinds(stores).last.$1, SetKind.normal);

      await tap(tester, 'Warm-up, 62.5 kg × 8');
      await tap(tester, 'Remove warm-up');
      await endNotes(tester);
      expect(kinds(stores).map((set) => set.$1), [
        for (var i = 0; i < 4; i++) SetKind.normal,
      ]);
    });
  });

  group('the weight of an exercise', () {
    PlannedExercise bench(SampleStores stores) =>
        pushDayOf(stores).exercises.first;

    Future<SampleStores> open(WidgetTester tester) async {
      final stores = await pumpPlan(tester, fixed: false);
      await tap(tester, 'Bench press, 4 × 8, 60 kg');
      return stores;
    }

    testWidgets('goes by last time and says the next one', (tester) async {
      await open(tester);

      expect(find.text('Next time'), findsOneWidget);
      expect(find.text('What you lifted last'), findsOneWidget);
      expect(find.bySemanticsLabel('More weight'), findsNothing);
    });

    testWidgets('climbs from the planned reps to four more', (tester) async {
      final stores = await open(tester);

      await tap(tester, 'Climbs');

      expect((bench(stores).way, bench(stores).range), (WeightWay.climbs, 12));
      expect(find.text('8 to 12'), findsOneWidget);
      expect(
        find.text('2.5 kg more once every set has 12 reps'),
        findsOneWidget,
      );
      await tap(tester, 'More reps');
      expect(bench(stores).sets.first.reps, 9);
      expect(bench(stores).range, 13);
    });

    testWidgets('the range opens on two steppers and comes back', (
      tester,
    ) async {
      final stores = await open(tester);
      await tap(tester, 'Climbs');

      await tap(tester, '8 to 12 reps, change the range');
      await tap(tester, 'More reps, to');
      await tap(tester, 'Done');

      // The sheet of the exercise is back.
      expect(find.text('Swap'), findsOneWidget);
      expect(bench(stores).range, 13);
      expect(find.text('8 to 13'), findsOneWidget);
      expect(find.text('Sets'), findsOneWidget);
    });

    testWidgets('leaving "Climbs" keeps the lower reps', (tester) async {
      final stores = await open(tester);
      await tap(tester, 'Climbs');

      await tap(tester, 'Last time');

      expect((bench(stores).way, bench(stores).range), (WeightWay.last, null));
      expect(bench(stores).sets.map((set) => set.reps), everyElement(8));
    });

    testWidgets('a fixed one starts at the next one and is stepped', (
      tester,
    ) async {
      final stores = await open(tester);

      await tap(tester, 'Fixed');
      await tap(tester, 'More weight');

      expect(bench(stores).way, WeightWay.fixed);
      expect(bench(stores).sets.map((set) => set.kg), everyElement(62.5));
      expect(find.text('The same in every workout'), findsOneWidget);
      expect(find.text('Next time'), findsNothing);
    });

    testWidgets('in "Each set" it is stepped only where it is used', (
      tester,
    ) async {
      await open(tester);

      await tap(tester, 'Each set');
      await tap(tester, 'Set 1, 60 kg × 8');
      expect(_weightField, findsNothing);
      expect(find.bySemanticsLabel('60 kg next time'), findsOneWidget);

      await tap(tester, 'Fixed');
      expect(_weightField, findsOneWidget);
    });

    testWidgets('explains the three ways and comes back', (tester) async {
      await open(tester);

      await tap(tester, 'What the three mean');

      expect(
        find.text(
          'You start with the weight you lifted last. Change it whenever you '
          'like.',
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          'Reps are a range, such as 8 to 12. Once every set reached 12, next '
          'time starts 2.5 kg heavier with 8 reps.',
        ),
        findsOneWidget,
      );
      expect(
        find.text('Always the weight you set here, whatever you lifted last.'),
        findsOneWidget,
      );
      await expectAccessibleTargets(tester);

      await tap(tester, 'Done');
      expect(find.text('Swap'), findsOneWidget);
    });

    testWidgets('never done, the weight to start with is stepped', (
      tester,
    ) async {
      final stores = sampleStores();
      await _only(
        stores,
        const ExerciseInfo(
          id: 'new',
          name: 'New press',
          kind: ExerciseKind.strength,
          equipment: Equipment.barbell,
        ),
      );
      await pumpPlan(tester, stores: stores, fixed: false);
      await tap(tester, 'New press, 3 × 9');

      expect(find.text('The weight to start with'), findsOneWidget);
      expect(find.text('Next time'), findsNothing);
      await tap(tester, 'More weight');
      expect(bench(stores).sets.map((set) => set.kg), everyElement(2.5));
    });
  });
}
