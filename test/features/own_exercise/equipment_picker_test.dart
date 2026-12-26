import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/features/own_exercise/equipment_picker.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/icons.dart';

import '../../helpers/contrast.dart';
import '../../helpers/dark.dart';
import '../../helpers/redesign_checks.dart';
import 'own_exercise_harness.dart';

void main() {
  testWidgets('chooses one, only its icon is light', (tester) async {
    final chosen = <Equipment>[];
    final picker = EquipmentPicker(
      choices: Equipment.values,
      selected: Equipment.cable,
      onChanged: chosen.add,
    );
    await pumpZ(tester, picker);

    final light = tester
        .widgetList<EquipmentGlyph>(find.byType(EquipmentGlyph))
        .where((glyph) => glyph.color == ZColors.light.onSelected);
    expect(light.single.equipment, Equipment.cable);
    await tap(tester, 'None');
    expect(chosen, [Equipment.bodyweight]);
    await expectAccessibleTargets(tester);
    await expectFitsLargeText(tester, picker);
  });

  testWidgets('its tiles can be told from the dark card', (tester) async {
    await pumpZ(
      tester,
      inDark(
        EquipmentPicker(
          choices: Equipment.values,
          selected: Equipment.cable,
          onChanged: (_) {},
        ),
      ),
    );

    final ground = groundsOf(tester, find.text('Machine')).single;
    expect(contrastOf(ground, ZColors.dark.card), greaterThan(1.2));
    expectTextsRead(tester, find.byType(EquipmentPicker));
  });
}
