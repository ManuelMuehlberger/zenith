import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/features/own_exercise/form_cards.dart';
import 'package:zenith/features/own_exercise/own_exercise_controller.dart';
import 'package:zenith/ui/controls.dart';

import '../../helpers/redesign_checks.dart';
import 'own_exercise_harness.dart';

void main() {
  testWidgets('name, kind and notes go into the form', (tester) async {
    final controller = OwnExerciseController(sampleStores().exercises);
    final cards = ListenableBuilder(
      listenable: controller,
      builder: (context, _) => SingleChildScrollView(
        child: Column(
          children: [
            NameCard(controller),
            LevelCard(controller),
            NotesCard(controller.noteField),
          ],
        ),
      ),
    );
    await pumpZ(tester, cards);

    await type(tester, 'Sled push');
    await tap(tester, 'Cardio');
    await tester.enterText(find.byType(TextField).last, 'Turf');
    await tester.tap(find.byType(ZSwitch));
    await tester.pumpAndSettle();

    expect(controller.nameField.text, 'Sled push');
    expect(controller.kind, ExerciseKind.cardio);
    expect(controller.noteField.text, 'Turf');
    expect(controller.logsLevel, isFalse);
    await expectAccessibleTargets(tester);
    await expectFitsLargeText(tester, cards);
    controller.dispose();
  });
}
