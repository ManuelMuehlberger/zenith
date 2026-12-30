import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/session.dart';
import 'package:zenith/features/exercises/exercise_chart.dart';
import 'package:zenith/features/exercises/exercise_hero.dart';
import 'package:zenith/features/exercises/exercise_info_page.dart';
import 'package:zenith/features/exercises/exercise_sessions.dart';
import 'package:zenith/features/exercises/info_cards.dart';
import 'package:zenith/features/exercises/media_deck.dart';
import 'package:zenith/features/exercises/muscle_card.dart';
import 'package:zenith/ui/lift_row.dart';

import '../../helpers/dark.dart';
import '../../helpers/redesign_checks.dart';
import 'exercises_harness.dart';

const _bench = ExerciseInfoPage(id: 'bench-press');

ExerciseChart _chart(WidgetTester tester) =>
    tester.widget<ExerciseChart>(find.byType(ExerciseChart));

double _top(WidgetTester tester, Type type) =>
    tester.getTopLeft(find.byType(type)).dy;

/// Finishes a workout with [sets] of one exercise.
Future<void> _train(SampleStores stores, String id, List<SetEntry> sets) async {
  await stores.session.startEmpty();
  await stores.session.addExercise(stores.exercises.byId(id)!);
  for (final set in sets) {
    await stores.session.logSet(
      stores.session.current!.exercises.single.id,
      set,
    );
  }
  await stores.session.finish(const FinishDetails(minutes: 10));
}

void main() {
  testWidgets('names the equipment below the muscles', (tester) async {
    await pumpExercises(tester, _bench, size: referenceSize);

    expect(find.text('Barbell'), findsOneWidget);
    expect(find.bySemanticsLabel('Barbell'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Barbell')).dy,
      lessThan(_top(tester, StepsCard)),
    );
  });

  testWidgets('names it too without muscles, and for body weight', (
    tester,
  ) async {
    final stores = sampleStores();
    await pumpExercises(
      tester,
      const ExerciseInfoPage(id: 'skipping-rope'),
      stores: stores,
    );
    expect(find.byType(MuscleCard), findsNothing);
    expect(find.text('Bodyweight'), findsOneWidget);
  });

  testWidgets('the equipment fits large text on a narrow screen', (
    tester,
  ) async {
    await expectFitsLargeText(tester, _bench, stores: sampleStores());
  });

  testWidgets('muscles, folded steps, then chart and workouts', (tester) async {
    await pumpExercises(tester, _bench);

    expect(find.text('Bench press'), findsOneWidget);
    expect(find.text('with front shoulders and triceps'), findsOneWidget);
    expect(find.text('76 kg max'), findsOneWidget);
    final order = [
      _top(tester, MuscleCard),
      _top(tester, StepsCard),
      _top(tester, ExerciseHero),
      _top(tester, ExerciseSessions),
    ];
    expect(order, [...order]..sort());
    // The chart still begins on the first screen.
    expect(
      tester.getCenter(find.text('76 kg max')).dy,
      lessThan(referenceSize.height),
    );
    // Nothing to swipe to, no other exercise to switch to, not an own one.
    expect(tester.getSize(find.byType(MuscleCard)).width, 366);
    expect(find.bySemanticsLabel('Choose another lift'), findsNothing);
    expect(find.bySemanticsLabel('More options'), findsNothing);

    expect(find.textContaining('eyes under the bar'), findsNothing);
    await tap(tester, 'How to');
    expect(find.textContaining('eyes under the bar'), findsOneWidget);
  });

  testWidgets('shows the three latest workouts, and all on a tap', (
    tester,
  ) async {
    await pumpExercises(tester, _bench);
    expect(find.byType(LiftRow), findsNWidgets(3));

    await tap(tester, 'All 17 workouts');

    expect(find.byType(LiftRow), findsNWidgets(17));
  });

  testWidgets('an exercise never done shows its steps and no chart', (
    tester,
  ) async {
    await pumpExercises(tester, const ExerciseInfoPage(id: 'plank'));

    expect(find.byType(MuscleCard), findsOneWidget);
    expect(find.text('Breathe and hold.'), findsOneWidget);
    // They cannot be folded away.
    expect(find.bySemanticsLabel('How to'), findsOneWidget);
    await tester.tap(find.text('How to'));
    await tester.pumpAndSettle();
    expect(find.text('Breathe and hold.'), findsOneWidget);
    expect(find.byType(ExerciseHero), findsNothing);
    expect(find.byType(ChartStartsCard), findsOneWidget);
  });

  testWidgets('the first workout brings the chart', (tester) async {
    final stores = await pumpExercises(
      tester,
      const ExerciseInfoPage(id: 'push-up'),
    );
    expect(find.byType(ChartStartsCard), findsOneWidget);

    await _train(stores, 'push-up', const [SetEntry.strength(reps: 12, kg: 0)]);
    await tester.pumpAndSettle();

    expect(find.byType(ChartStartsCard), findsNothing);
    expect(find.text('Most reps'), findsOneWidget);
    expect(find.byType(LiftRow), findsOneWidget);
  });

  testWidgets('cardio has no muscles, and its chart comes first', (
    tester,
  ) async {
    const bike = ExerciseInfoPage(id: 'exercise-bike');
    final stores = await pumpExercises(tester, bike);
    expect(find.byType(MediaDeck), findsNothing);
    expect(_top(tester, StepsCard), lessThan(_top(tester, ChartStartsCard)));

    for (final seconds in [600, 624]) {
      await _train(stores, 'exercise-bike', [
        SetEntry.cardio(seconds: seconds, level: 5),
      ]);
    }
    await tester.pumpAndSettle();

    expect(find.text('Longest time'), findsOneWidget);
    expect(find.text('10:24'), findsWidgets);
    expect(_top(tester, ExerciseHero), lessThan(_top(tester, StepsCard)));
  });

  testWidgets('an own exercise has its picture beside its muscles', (
    tester,
  ) async {
    final stores = sampleStores();
    final own = await createOwn(stores, imagePath: '/nowhere.jpg');
    await pumpExercises(tester, ExerciseInfoPage(id: own.id), stores: stores);

    expect(find.text('Pad on the bar'), findsOneWidget);
    final picture = tester.getRect(find.byType(PictureCard));
    final muscles = tester.getRect(find.byType(MuscleCard));
    expect(picture.left, 12);
    expect(muscles.left, picture.right + 10);
    expect(picture.height, muscles.height);
    expect(find.bySemanticsLabel('More options'), findsOneWidget);

    await stores.exercises.delete(own.id);
    await tester.pumpAndSettle();
    expect(find.text('Zercher squat'), findsNothing);
  });

  testWidgets('a deleted exercise keeps its chart and workouts', (
    tester,
  ) async {
    final stores = sampleStores();
    final own = await createOwn(stores);
    await _train(stores, own.id, const [SetEntry.strength(reps: 5, kg: 60)]);
    await stores.exercises.delete(own.id);
    await pumpExercises(tester, ExerciseInfoPage(id: own.id), stores: stores);

    expect(find.text('Zercher squat'), findsOneWidget);
    expect(find.byType(ExerciseHero), findsOneWidget);
    expect(find.byType(MuscleCard), findsNothing);
    expect(find.bySemanticsLabel('More options'), findsNothing);
  });

  testWidgets('picks a day by dragging and lets it go with the timeframe', (
    tester,
  ) async {
    await pumpExercises(tester, _bench);
    expect(find.text('7d'), findsOneWidget);
    await tap(tester, 'Timeframe, now 7 days. Change it');
    await tap(tester, '6 months');
    final chart = tester.getRect(find.byType(ExerciseChart));

    await tester.dragFrom(
      chart.centerRight - const Offset(2, 0),
      Offset(4 - chart.width, 0),
    );
    await tester.pumpAndSettle();
    expect(_chart(tester).selected, 0);
    expect(find.text('Heaviest set, Wed 19 Aug'), findsOneWidget);
    expect(find.text('19 Aug'), findsWidgets);

    await tap(tester, 'Timeframe, now 6 months. Change it');
    await tap(tester, '4 weeks');
    expect(_chart(tester).selected, isNull);
    expect(find.textContaining('in 4 weeks'), findsOneWidget);
  });

  testWidgets('lets the day go on a tap outside, not on a scroll', (
    tester,
  ) async {
    await pumpExercises(tester, _bench, size: referenceSize);
    final chart = tester.getRect(find.byType(ExerciseChart));
    await tester.tapAt(chart.centerLeft + const Offset(4, 0));
    await tester.pumpAndSettle();
    expect(_chart(tester).selected, 0);

    await tester.dragFrom(const Offset(200, 200), const Offset(0, -40));
    await tester.pumpAndSettle();
    expect(_chart(tester).selected, 0);

    // Beside the name in the header.
    await tester.tapAt(const Offset(340, 34));
    await tester.pumpAndSettle();
    expect(_chart(tester).selected, isNull);
  });

  testWidgets('shows pounds', (tester) async {
    final stores = sampleStores();
    await stores.profile.save(const Profile(name: 'Alex', unit: WeightUnit.lb));
    await pumpExercises(tester, _bench, stores: stores);

    expect(find.textContaining(' kg'), findsNothing);
    expect(find.text('168 lb max'), findsOneWidget);
  });

  testWidgets('follows the phone into dark', (tester) async {
    setPhoneDark(tester);
    await pumpExercises(tester, _bench);

    for (final part in [MuscleCard, StepsCard, ExerciseSessions]) {
      expectTextsRead(tester, find.byType(part));
    }
  });

  testWidgets('accessible, large text and reduced motion', (tester) async {
    final stores = sampleStores();
    final own = await createOwn(stores, imagePath: '/nowhere.jpg');
    final page = ExerciseInfoPage(id: own.id);
    await pumpExercises(tester, page, stores: stores, size: referenceSize);
    await expectAccessibleTargets(tester);
    await pumpExercises(tester, _bench);
    await expectAccessibleTargets(tester);

    await expectFitsLargeText(tester, _bench, stores: sampleStores());
    await expectFitsLargeText(tester, page, stores: stores);
    await expectStillWhenCalm(tester, _bench, stores: sampleStores());
  });
}
