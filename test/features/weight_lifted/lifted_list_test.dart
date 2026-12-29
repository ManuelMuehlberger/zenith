import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/features/exercises/exercise_info_page.dart';
import 'package:zenith/features/weight_lifted/lifted_list.dart';

import '../../helpers/lifted.dart';
import '../../helpers/redesign_checks.dart';
import 'lifted_harness.dart';

void main() {
  testWidgets('shows the weight of each exercise in the unit', (tester) async {
    final report = liftedOf(Timeframe.days7, [
      lifted(1, {bench: 1200, squat: 100}),
    ]);
    await pumpZ(
      tester,
      LiftedList(exercises: report.exercises, unit: WeightUnit.lb),
    );
    expect(find.text('2,646 lb'), findsOneWidget);
    expect(find.text('220 lb'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Bench press')).dy,
      lessThan(tester.getTopLeft(find.text('Squat')).dy),
    );
  });

  testWidgets('opens an exercise from the list', (tester) async {
    await pumpLifted(tester, size: const Size(390, 2400));
    await tester.tap(find.text(reportOf(tester).exercises.first.exercise.name));
    await tester.pumpAndSettle();
    expect(find.byType(ExerciseInfoPage), findsOneWidget);
  });
}
