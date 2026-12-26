import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/features/own_exercise/muscle_picker.dart';
import 'package:zenith/features/own_exercise/own_exercise_controller.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/figure.dart';

import '../../helpers/contrast.dart';
import '../../helpers/dark.dart';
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

  testWidgets('both halves read in dark, the chosen one is white', (
    tester,
  ) async {
    final controller = OwnExerciseController(sampleStores().exercises)
      ..mode = TapMode.help;
    await pumpZ(
      tester,
      inDark(
        SingleChildScrollView(
          child: MusclePicker(controller: controller, shape: FigureShape.male),
        ),
      ),
    );

    expectTextsRead(tester, find.byType(MusclePicker));
    expect(groundsOf(tester, find.text('Helping muscles')), [
      ZColors.dark.selected,
    ]);
    final other = groundsOf(tester, find.text('Main muscle')).single;
    expect(contrastOf(other, ZColors.dark.card), greaterThan(1.2));
    controller.dispose();
  });
}
