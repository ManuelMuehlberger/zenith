import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/home/plan_hold_sheet.dart';

import '../../helpers/redesign_checks.dart';

void main() {
  testWidgets('a row closes the sheet and does what it says', (tester) async {
    var edited = 0;
    var deleted = 0;
    await pumpZ(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => showPlanHoldSheet(
            context,
            name: 'Push day',
            actions: (edit: () => edited++, delete: () => deleted++),
          ),
          child: const Text('open'),
        ),
      ),
      size: const Size(360, 780),
      textScale: 2,
    );
    for (final label in [editPlanLabel, deletePlanLabel]) {
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('Push day'), findsOneWidget);
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(find.text('Push day'), findsNothing);
    }
    expect((edited, deleted), (1, 1));
    expect(tester.takeException(), isNull);
  });
}
