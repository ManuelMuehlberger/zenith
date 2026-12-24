import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/features/exercises/equipment_glyph.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/icons.dart';

import '../../helpers/redesign_checks.dart';

void main() {
  testWidgets('draws the icon without its square', (tester) async {
    await pumpZ(tester, const EquipmentGlyph(Equipment.machine));

    final icon = find.byType(EquipmentIcon);
    expect(tester.element(icon).z.page.a, 0);
    expect(tester.getSize(find.byType(EquipmentGlyph)), const Size(26, 26));
    expect(equipmentName(Equipment.machine), 'Machine');
  });
}
