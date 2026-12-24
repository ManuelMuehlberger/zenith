import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/running/set_lines.dart';
import 'package:zenith/ui/icons.dart';

import '../../helpers/redesign_checks.dart';

void main() {
  testWidgets('a logged set has a check, another one its number', (
    tester,
  ) async {
    await pumpZ(
      tester,
      const Column(
        children: [
          SetMark(SetMarkKind.done, number: 1),
          SetMark(SetMarkKind.open, number: 2),
        ],
      ),
    );

    expect(find.byType(ZGlyph), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('1'), findsNothing);
  });

  testWidgets('a line with a tap is a large enough button', (tester) async {
    var taps = 0;
    await pumpZ(
      tester,
      SizedBox(
        height: 48,
        child: SetLineRow(
          text: '40 kg × 8',
          label: 'Edit set 1',
          onTap: () => taps++,
        ),
      ),
    );

    await tester.tap(find.bySemanticsLabel('Edit set 1'));

    expect(taps, 1);
    await expectAccessibleTargets(tester);
  });

  testWidgets('stacked, "Last time" is below "Goal"', (tester) async {
    await pumpZ(
      tester,
      const GoalLine(
        number: 2,
        goal: '40 kg × 8',
        last: '37.5 kg × 8',
        stacked: true,
      ),
    );

    expect(
      tester.getTopLeft(find.textContaining('Last time')).dy,
      greaterThanOrEqualTo(
        tester.getBottomLeft(find.textContaining('Goal')).dy,
      ),
    );
  });
}
