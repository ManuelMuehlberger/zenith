import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/training/choice_pill.dart';

import '../../helpers/redesign_checks.dart';

void main() {
  testWidgets('says whether it is chosen, and can be tapped', (tester) async {
    final semantics = tester.ensureSemantics();
    var taps = 0;
    await pumpZ(
      tester,
      SizedBox(
        width: 160,
        child: ChoicePill('One side', chosen: true, onTap: () => taps++),
      ),
    );

    expect(
      tester.getSemantics(find.bySemanticsLabel('One side')),
      isSemantics(isSelected: true, isButton: true),
    );
    await tester.tap(find.text('One side'));
    expect(taps, 1);
    await expectAccessibleTargets(tester);
    semantics.dispose();
  });

  testWidgets('a long label fits', (tester) async {
    await pumpZ(
      tester,
      SizedBox(
        width: 90,
        child: ChoicePill('Both sides', chosen: false, onTap: () {}),
      ),
      textScale: 2,
    );

    expect(tester.takeException(), isNull);
  });
}
