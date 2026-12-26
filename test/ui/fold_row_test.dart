import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/fold_row.dart';

import '../helpers/dark.dart';
import '../helpers/redesign_checks.dart';

void main() {
  testWidgets('says whether it is open and turns its arrow', (tester) async {
    var taps = 0;
    Future<void> pump({required bool open}) =>
        pumpZ(tester, ZFoldRow('How to', open: open, onTap: () => taps++));
    double turns() =>
        tester.widget<AnimatedRotation>(find.byType(AnimatedRotation)).turns;

    await pump(open: false);
    expect(turns(), 0);
    expect(
      tester.getSemantics(find.bySemanticsLabel('How to')),
      isSemantics(
        label: 'How to',
        isButton: true,
        hasExpandedState: true,
        isExpanded: false,
        hasTapAction: true,
      ),
    );
    await tester.tap(find.text('How to'));
    expect(taps, 1);
    await expectAccessibleTargets(tester);

    await pump(open: true);
    expect(turns(), 0.5);
    expect(
      tester.getSemantics(find.bySemanticsLabel('How to')),
      isSemantics(hasExpandedState: true, isExpanded: true),
    );
  });

  testWidgets('its arrow can be seen in dark', (tester) async {
    await pumpZ(
      tester,
      inDark(ZFoldRow('How to', open: false, onTap: () {})),
      dark: true,
    );
    expectIconsRead(tester, find.byType(ZFoldRow));
  });
}
