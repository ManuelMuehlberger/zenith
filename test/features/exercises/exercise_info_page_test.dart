import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/features/exercises/exercise_info_page.dart';
import 'package:zenith/features/exercises/info_cards.dart';
import 'package:zenith/features/exercises/muscle_card.dart';
import 'package:zenith/features/exercises/results_card.dart';
import 'package:zenith/features/strength/exercise_progress_page.dart';

import '../../helpers/redesign_checks.dart';
import 'exercises_harness.dart';

const _bench = ExerciseInfoPage(id: 'bench-press');

void main() {
  testWidgets('shows muscles, results and steps', (tester) async {
    await pumpExercises(tester, _bench, size: referenceSize);

    expect(find.text('Bench press'), findsOneWidget);
    expect(find.text('Shoulders, Triceps'), findsOneWidget);
    expect(find.text('60 kg'), findsOneWidget);
    expect(find.text('17'), findsOneWidget);
    expect(find.text('How to'), findsOneWidget);
    // Not an own exercise.
    expect(find.bySemanticsLabel('More options'), findsNothing);
    final results = tester.getRect(find.byType(ResultsCard));
    expect(results.top, closeTo(298, 2));
    expect(results.height, closeTo(84, 2));

    await tester.tap(find.text('60 kg'));
    await tester.pumpAndSettle();
    expect(find.byType(ExerciseProgressPage), findsOneWidget);
  });

  testWidgets('an exercise without a muscle has no muscle card', (
    tester,
  ) async {
    await pumpExercises(tester, const ExerciseInfoPage(id: 'exercise-bike'));

    expect(find.byType(MuscleCard), findsNothing);
    expect(find.byType(ResultsCard), findsNothing);
    expect(find.byType(StepsCard), findsOneWidget);
  });

  testWidgets('an own exercise shows its note and picture and follows edits', (
    tester,
  ) async {
    final stores = sampleStores();
    final own = await createOwn(stores, imagePath: '/nowhere.jpg');
    await pumpExercises(tester, ExerciseInfoPage(id: own.id), stores: stores);

    expect(find.text('Pad on the bar'), findsOneWidget);
    expect(find.byType(PictureCard), findsOneWidget);
    expect(find.bySemanticsLabel('More options'), findsOneWidget);

    await stores.exercises.delete(own.id);
    await tester.pumpAndSettle();
    expect(find.text('Zercher squat'), findsNothing);
  });

  testWidgets('accessible, large text and reduced motion', (tester) async {
    final stores = sampleStores();
    final own = await createOwn(stores);
    await pumpExercises(
      tester,
      ExerciseInfoPage(id: own.id),
      stores: stores,
      size: referenceSize,
    );
    await expectAccessibleTargets(tester);

    await expectFitsLargeText(tester, _bench, stores: sampleStores());
    await expectStillWhenCalm(tester, _bench, stores: sampleStores());
  });
}
