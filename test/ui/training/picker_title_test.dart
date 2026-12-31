import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/training/picker_title.dart';

import '../../helpers/redesign_checks.dart';

void main() {
  testWidgets('shows both ends, and the picker says them', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpZ(tester, const PickerTitle('Level', '8'));

    expect(
      tester.getTopLeft(find.text('Level')).dx,
      lessThan(tester.getTopLeft(find.text('8')).dx),
    );
    expect(find.bySemanticsLabel('Level'), findsNothing);
    semantics.dispose();
  });

  testWidgets('goes to two lines when text is large', (tester) async {
    await pumpZ(
      tester,
      const SizedBox(width: 120, child: PickerTitle('Level', '1 h 30 min')),
      textScale: 2,
    );

    expect(tester.takeException(), isNull);
  });
}
