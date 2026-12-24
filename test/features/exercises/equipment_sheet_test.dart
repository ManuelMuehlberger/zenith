import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/features/exercises/equipment_sheet.dart';
import 'package:zenith/ui/icons.dart';

import '../../helpers/redesign_checks.dart';
import 'exercises_harness.dart';

void main() {
  testWidgets('a tap chooses and closes', (tester) async {
    final chosen = <Equipment?>[];
    await pumpZ(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => showEquipmentSheet(
            context,
            selected: Equipment.cable,
            onChosen: chosen.add,
          ),
          child: const Text('open'),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await expectAccessibleTargets(tester);
    final semantics = tester.ensureSemantics();
    expect(
      tester.getSemantics(find.text('Cable')),
      isSemantics(isSelected: true),
    );
    semantics.dispose();

    expect(find.byType(EquipmentGlyph), findsNWidgets(5));

    await tap(tester, 'Any equipment');

    expect(chosen, [null]);
    expect(find.text('Equipment'), findsNothing);
  });
}
