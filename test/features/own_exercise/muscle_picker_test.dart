import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/features/own_exercise/muscle_picker.dart';
import 'package:zenith/features/own_exercise/own_exercise_controller.dart';
import 'package:zenith/ui/figure.dart';

import '../../helpers/redesign_checks.dart';
import 'own_exercise_harness.dart';

void main() {
  testWidgets('taps on the figure choose, the slots switch', (tester) async {
    final controller = OwnExerciseController(sampleStores().exercises);
    final picker = ListenableBuilder(
      listenable: controller,
      builder: (context, _) => SingleChildScrollView(
        child: MusclePicker(controller: controller, shape: FigureShape.male),
      ),
    );
    await pumpZ(tester, picker);

    expect(find.text('Not chosen'), findsOneWidget);
    await tapMuscle(tester, 'Chest');
    await tapMuscle(tester, 'Triceps');
    expect(controller.main, Muscle.chest);
    expect(controller.helpers, [Muscle.triceps]);
    await tap(tester, 'Main muscle');
    expect(find.text('Tap the main muscle'), findsOneWidget);
    expect(tester.getSize(find.byType(BodyFigure).first), const Size(140, 304));
    await expectAccessibleTargets(tester);
    await expectFitsLargeText(tester, picker);
    controller.dispose();
  });
}
