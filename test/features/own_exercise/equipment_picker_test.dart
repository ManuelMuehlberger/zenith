import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/features/own_exercise/equipment_picker.dart';

import '../../helpers/redesign_checks.dart';
import 'own_exercise_harness.dart';

void main() {
  testWidgets('chooses one, only its icon is turned light', (tester) async {
    final chosen = <Equipment>[];
    final picker = EquipmentPicker(
      choices: Equipment.values,
      selected: Equipment.cable,
      onChanged: chosen.add,
    );
    await pumpZ(tester, picker);

    expect(find.byType(ColorFiltered), findsOneWidget);
    await tap(tester, 'None');
    expect(chosen, [Equipment.bodyweight]);
    await expectAccessibleTargets(tester);
    await expectFitsLargeText(tester, picker);
  });
}
