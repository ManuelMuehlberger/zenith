import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/features/exercises/exercise_picker_page.dart';

import 'exercises_harness.dart';

void main() {
  testWidgets('adds several', (tester) async {
    await pumpExercises(tester, const ExercisePickerPage());

    expect(find.text('Add exercises'), findsOneWidget);
    expect(find.bySemanticsLabel('Add Lunge'), findsOneWidget);
  });

  testWidgets('chooses one for a swap', (tester) async {
    await pumpExercises(tester, const ExercisePickerPage(single: true));

    expect(find.text('Swap exercise'), findsOneWidget);
    expect(find.bySemanticsLabel('Add Lunge'), findsNothing);
  });

  testWidgets('switches out with the closest first and last results', (
    tester,
  ) async {
    final stores = sampleStores();
    await pumpExercises(
      tester,
      const ExercisePickerPage(
        single: true,
        replacing: 'bench-press',
        unavailable: {'bench-press'},
      ),
      stores: stores,
    );

    expect(find.text('Switch out for'), findsOneWidget);
    expect(find.text('Closest to Bench press'), findsOneWidget);
    expect(find.textContaining('Last time '), findsWidgets);
    expect(find.text('Bench press'), findsNothing);

    await tap(tester, 'Chest');
    expect(find.text('Closest to Bench press'), findsNothing);
  });
}
