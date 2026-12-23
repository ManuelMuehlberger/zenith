import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/features/exercises/exercise_library_page.dart';

import '../../helpers/redesign_checks.dart';
import 'exercises_harness.dart';

void main() {
  testWidgets('lists exercises without adding', (tester) async {
    await pumpExercises(tester, const ExerciseLibraryPage());

    expect(find.text('Exercises'), findsOneWidget);
    expect(find.text('Create your own'), findsOneWidget);
    expect(find.bySemanticsLabel('Add Lunge'), findsNothing);
    await expectAccessibleTargets(tester);
  });
}
