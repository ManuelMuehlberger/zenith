import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/insights/insight_card.dart';
import 'package:zenith/ui/surfaces.dart';

import '../../helpers/dark.dart';
import '../../helpers/redesign_checks.dart';
import 'insights_harness.dart';

InsightTile _tile(VoidCallback onTap, {String? note}) => InsightTile(
  title: 'Volume',
  surface: ZSurface.peach,
  onTap: onTap,
  value: '377 reps',
  note: note,
);

void main() {
  testWidgets('opens with a tap and is one named target', (tester) async {
    var taps = 0;
    await pumpCard(tester, _tile(() => taps++, note: 'More than usual'));

    await tester.tap(find.text('377 reps'));

    expect(taps, 1);
    expect(find.byType(CardArrow), findsOneWidget);
    await expectAccessibleTargets(tester);
  });

  testWidgets('gives two tiles one height', (tester) async {
    await pumpCard(
      tester,
      TilePair(
        _tile(() {}),
        _tile(() {}, note: 'A line long enough to take two lines here'),
      ),
    );

    final tiles = find.byType(InsightTile);
    expect(
      tester.getSize(tiles.first).height,
      tester.getSize(tiles.last).height,
    );
    expect(tester.getTopLeft(tiles.first).dy, tester.getTopLeft(tiles.last).dy);
  });

  testWidgets('stacks them with large text', (tester) async {
    await pumpCard(
      tester,
      TilePair(_tile(() {}), _tile(() {})),
      textScale: 2,
      width: 360,
    );

    final tiles = find.byType(InsightTile);
    expect(
      tester.getTopLeft(tiles.last).dy,
      greaterThan(tester.getBottomLeft(tiles.first).dy),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('keeps a value and its note on one line', (tester) async {
    await pumpCard(tester, const ValueWithNote('280 reps', 'a week'));

    expect(
      tester.getBottomLeft(find.text('280 reps')).dy,
      closeTo(tester.getBottomLeft(find.text('a week')).dy, 4),
    );
  });

  testWidgets('the arrow stands out on every surface in dark', (tester) async {
    for (final surface in ZSurface.values) {
      await pumpCard(
        tester,
        inDark(
          InsightCard(
            surface: surface,
            padding: EdgeInsets.zero,
            onTap: () {},
            child: const SizedBox(height: 60),
          ),
        ),
      );
      expectIconsRead(tester, find.byType(InsightCard));
    }
  });
}
