import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/running/set_lines.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/icons.dart';

import '../../helpers/contrast.dart';
import '../../helpers/dark.dart';
import '../../helpers/redesign_checks.dart';

void main() {
  testWidgets('the check of a logged set can be seen in its circle', (
    tester,
  ) async {
    for (final dark in [false, true]) {
      for (final gold in [false, true]) {
        await pumpZ(
          tester,
          inDark(SetMark(SetMarkKind.done, number: 1, gold: gold), dark: dark),
        );
        final circle = tester.widget<Container>(find.byType(Container));
        final check = tester.widget<ZGlyph>(find.byType(ZGlyph));
        expect(
          contrastOf(
            check.color!,
            (circle.decoration! as BoxDecoration).color!,
          ),
          greaterThanOrEqualTo(3),
        );
      }
    }
  });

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

  testWidgets('a gold mark glows, its note goes where there is no room', (
    tester,
  ) async {
    Future<void> pump(double width) => pumpZ(
      tester,
      SizedBox(
        width: width,
        height: 48,
        child: const SetLineRow(
          text: '100 kg × 5',
          label: 'Set 1',
          note: '+9% in 6 weeks',
          mark: SetMark(SetMarkKind.done, number: 1, gold: true),
        ),
      ),
    );

    await pump(360);
    expect(find.text('+9% in 6 weeks'), findsOneWidget);
    final mark = tester.widget<Container>(
      find.descendant(
        of: find.byType(SetMark),
        matching: find.byType(Container),
      ),
    );
    expect((mark.decoration! as BoxDecoration).color, ZColors.light.goldMark);
    await pump(220);
    expect(find.text('+9% in 6 weeks'), findsNothing);
  });
}
