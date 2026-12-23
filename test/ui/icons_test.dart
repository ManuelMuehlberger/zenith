import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/ui/icons.dart';

import '../helpers/redesign_checks.dart';

void main() {
  testWidgets('icons keep their size', (tester) async {
    await pumpZ(
      tester,
      const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ZGlyph(ZIcon.add),
          EquipmentIcon(Equipment.cable),
          MoodFace(4),
        ],
      ),
    );

    expect(tester.getSize(find.byType(ZGlyph).first), const Size(24, 24));
    expect(tester.getSize(find.byType(EquipmentIcon)), const Size(48, 48));
    expect(tester.getSize(find.byType(MoodFace)), const Size(38, 38));
    expect(find.bySemanticsLabel('Cable'), findsOneWidget);
    expect(find.bySemanticsLabel('Good'), findsOneWidget);
  });
}
