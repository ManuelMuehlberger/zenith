import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/features/strength/strength_controller.dart';
import 'package:zenith/features/strength/waves_card.dart';
import 'package:zenith/features/strength/waves_graph.dart';

import '../../helpers/redesign_checks.dart';
import 'strength_harness.dart';

Future<void> _pump(
  WidgetTester tester,
  List<ExerciseStrength> exercises,
  StrengthController controller,
) => pumpZ(
  tester,
  SingleChildScrollView(
    child: ListenableBuilder(
      listenable: controller,
      builder: (context, _) => WavesCard(
        exercises: exercises,
        frame: Timeframe.all,
        today: today,
        unit: WeightUnit.kg,
        shape: FigureShape.female,
        controller: controller,
      ),
    ),
  ),
  size: const Size(366, 900),
);

void main() {
  testWidgets('is 560 high in every view', (tester) async {
    final controller = StrengthController();
    final exercises = [strength('a', percent: 40), strength('b')];
    await _pump(tester, exercises, controller);
    double height() => tester.getSize(find.byType(WavesCard)).height;

    expect(height(), 560);
    controller.toggleExercise('a');
    await tester.pumpAndSettle();
    expect(height(), 560);
    controller.toggleFigure();
    await tester.pumpAndSettle();
    expect(height(), 560);
  });

  testWidgets('hides the chips of a single muscle', (tester) async {
    await _pump(tester, [strength('a')], StrengthController());

    expect(find.text('All'), findsNothing);
    expect(find.byType(WavesGraph), findsOneWidget);
  });

  testWidgets('is only words without any weight', (tester) async {
    await _pump(tester, const [], StrengthController());

    expect(find.text('Not yet'), findsOneWidget);
    expect(find.byType(WavesGraph), findsNothing);
  });
}
