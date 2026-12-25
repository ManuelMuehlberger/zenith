import 'package:zenith/ui/awards.dart';
import 'package:zenith/features/history/medal_rows.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/features/history/past_exercises_card.dart';
import 'package:zenith/ui/surfaces.dart';
import 'package:zenith/domain/history.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/plan.dart';

import '../../helpers/redesign_checks.dart';
import 'history_harness.dart';

void main() {
  testWidgets('shows what was lifted and the change', (tester) async {
    final stores = sampleStores();
    final workout = december(stores, 16);
    String? corrected;
    await pumpCard(
      tester,
      PastExercisesCard(
        workout,
        summary: stores.insights.summary(workout),
        today: sampleDay,
        unit: WeightUnit.kg,
        onCorrect: (id) => corrected = id,
      ),
    );

    expect(find.text('Change since 9 Dec'), findsOneWidget);
    expect(find.byType(ZChangePill), findsNWidgets(4));
    await tap(tester, 'Correct Bench press, 4 × 8, 60 kg');
    expect(corrected, workout.exercises.first.id);
    await expectAccessibleTargets(tester);
  });

  testWidgets('names no day where the changes are from different days', (
    tester,
  ) async {
    final stores = sampleStores();
    final workout = december(stores, 16);
    final summary = stores.insights.summary(workout);
    await pumpCard(
      tester,
      PastExercisesCard(
        workout,
        summary: WorkoutSummary(
          workout: workout,
          changes: summary.changes,
          newBests: const [],
          doneThisWeek: 1,
        ),
        today: sampleDay,
        unit: WeightUnit.kg,
        onCorrect: (_) {},
      ),
    );

    expect(find.text('Change since last time'), findsOneWidget);
  });

  testWidgets('has no changes for a first time', (tester) async {
    final workout = add(
      sampleStores(),
      id: 'run',
      at: sampleDay,
      exercises: [cardio()],
    );
    await pumpCard(
      tester,
      PastExercisesCard(
        workout,
        summary: null,
        today: sampleDay,
        unit: WeightUnit.kg,
        onCorrect: (_) {},
      ),
    );

    expect(find.textContaining('Change since'), findsNothing);
    expect(find.byType(ZChangePill), findsNothing);
  });

  test('hides a level that is not logged', () {
    final with5 = cardio();
    final without = cardio(logsLevel: false);

    expect(liftedText(with5, with5.sets, WeightUnit.kg), contains('level 5'));
    expect(
      liftedText(without, without.sets, WeightUnit.kg),
      isNot(contains('level')),
    );
  });

  testWidgets('fits large text in lb', (tester) async {
    final stores = sampleStores();
    final workout = december(stores, 16);
    await pumpCard(
      tester,
      PastExercisesCard(
        workout,
        summary: stores.insights.summary(workout),
        today: sampleDay,
        unit: WeightUnit.lb,
        onCorrect: (_) {},
      ),
      textScale: 2,
      width: 360,
    );

    expect(find.textContaining('lb'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('weight added to the body has a plus', (tester) async {
    final stores = sampleStores();
    final pullUps = PastExercise(
      id: 'pulls',
      exercise: stores.exercises.all.firstWhere((e) => e.name == 'Pull-up'),
      sets: const [SetEntry.strength(reps: 8, kg: 12.5)],
    );
    await pumpCard(
      tester,
      PastExercisesCard(
        add(stores, id: 'pulls', at: sampleDay, exercises: [pullUps]),
        summary: null,
        today: sampleDay,
        unit: WeightUnit.kg,
        onCorrect: (_) {},
      ),
    );

    expect(find.text('+12.5 kg × 8'), findsOneWidget);
  });

  testWidgets('exercises with a medal come first, without a change pill', (
    tester,
  ) async {
    final stores = sampleStores();
    final workout = december(stores, 21);
    final summary = stores.insights.summary(workout);
    await pumpCard(
      tester,
      PastExercisesCard(
        workout,
        summary: summary,
        medals: AchievementData.reachedBy(stores, summary.milestones),
        today: sampleDay,
        unit: WeightUnit.kg,
        onCorrect: (_) {},
      ),
    );

    final rows = tester.widgetList<MedalRow>(find.byType(MedalRow));
    expect(rows, isNotEmpty);
    expect(rows.any((row) => row.medals.body != null), isTrue);
    expect(
      find.byType(ZChangePill).evaluate().length,
      workout.exercises.length - rows.length,
    );
    expect(tester.takeException(), isNull);
  });
}
