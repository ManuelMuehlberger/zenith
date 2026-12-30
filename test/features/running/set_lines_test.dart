import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/running/card_sizes.dart';
import 'package:zenith/features/running/set_lines.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/icons.dart';

import '../../helpers/contrast.dart';
import '../../helpers/dark.dart';
import '../../helpers/redesign_checks.dart';
import 'package:zenith/domain/set_kind.dart';

void main() {
  testWidgets('the active arrow lines up with a logged set and opens the row', (
    tester,
  ) async {
    var taps = 0;
    await pumpZ(
      tester,
      SizedBox(
        width: 360,
        child: Column(
          children: [
            SizedBox(
              height: 48,
              child: SetLineRow(
                text: '40 kg × 8',
                label: 'Set 1',
                open: false,
                onTap: () {},
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(
                left: GoalLine.inset,
                right: cardPad,
              ),
              child: SizedBox(
                height: 48,
                child: GoalLine(
                  kind: SetKind.normal,
                  number: 2,
                  name: 'Set 2',
                  goal: '40 kg × 8',
                  stacked: false,
                  open: false,
                  onToggle: () => taps++,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    final arrows = find.byType(SetArrow);
    expect(arrows, findsNWidgets(2));
    expect(
      tester.getRect(arrows.last).right,
      tester.getRect(arrows.first).right,
    );
    expect(tester.getSize(arrows.last), tester.getSize(arrows.first));
    await tester.tapAt(tester.getCenter(arrows.last));
    await tester.pumpAndSettle();
    expect(taps, 1);
  });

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
      GoalLine(
        kind: SetKind.normal,
        number: 2,
        name: 'Set 2',
        goal: '40 kg × 8',
        last: '37.5 kg × 8',
        stacked: true,
        open: false,
        onToggle: () {},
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

  testWidgets('an open warm-up says so, with last time where it fits', (
    tester,
  ) async {
    Future<void> pump(double width) => pumpZ(
      tester,
      SizedBox(
        width: width,
        child: GoalLine(
          kind: SetKind.warmUp,
          number: 1,
          name: 'Warm-up',
          goal: '20 kg × 10',
          last: '20 kg × 10',
          stacked: false,
          open: false,
          onToggle: () {},
        ),
      ),
    );

    await pump(360);
    expect(find.text('Warm-up'), findsOneWidget);
    expect(find.textContaining('Goal'), findsNothing);
    expect(find.textContaining('Last time'), findsOneWidget);
    await pump(200);
    expect(find.textContaining('Last time'), findsNothing);
  });

  testWidgets('the arrow turns over while its row is open', (tester) async {
    for (final open in [false, true]) {
      await pumpZ(tester, SetArrow(open: open));
      await tester.pumpAndSettle();
      expect(
        tester.widget<AnimatedRotation>(find.byType(AnimatedRotation)).turns,
        open ? 0.5 : 0,
      );
    }
  });

  testWidgets('a word before the text stands beside it', (tester) async {
    await pumpZ(
      tester,
      const SetLineRow(lead: 'Logged ', text: '60 kg × 8', label: 'Set 1'),
    );

    expect(find.text('Logged 60 kg × 8'), findsOneWidget);
  });

  testWidgets('measures a text as wide as it is drawn', (tester) async {
    await pumpZ(tester, const Center(child: Text('3 sets')), textScale: 2);
    final context = tester.element(find.text('3 sets'));

    expect(
      textWidth(context, '3 sets', DefaultTextStyle.of(context).style),
      closeTo(tester.getSize(find.text('3 sets')).width, 1),
    );
  });
}
