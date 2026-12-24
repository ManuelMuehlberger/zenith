import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/charts/bars.dart';

import '../../helpers/redesign_checks.dart';

const _z = ZColors.light;

String _say(int index) => 'bar $index';

Future<void> _show(WidgetTester tester, ZBars bars, {double width = 100}) =>
    pumpZ(tester, SizedBox(width: width, child: bars));

Finder get _paint => find.descendant(
  of: find.byType(ZBars),
  matching: find.byType(RepaintBoundary),
);

/// A bar from [left], [width] wide and [height] high in a chart of 130.
RRect _bar(double left, double width, double height) => RRect.fromRectAndRadius(
  Rect.fromLTWH(left, 130 - height, width, height),
  Radius.circular(width / 3 > 12 ? 12 : width / 3),
);

void main() {
  testWidgets('one value fills the height', (tester) async {
    await _show(tester, const ZBars(values: [7], describe: _say));

    expect(_paint, paints..rrect(rrect: _bar(28, 44, 130)));
  });

  testWidgets('equal values are equally high, 4 apart', (tester) async {
    await _show(tester, const ZBars(values: [5, 5], describe: _say));

    expect(
      _paint,
      paints
        ..rrect(rrect: _bar(3, 44, 130))
        ..rrect(rrect: _bar(53, 44, 130)),
    );
  });

  testWidgets('zeros leave stubs of 3', (tester) async {
    await _show(tester, const ZBars(values: [0, 0], describe: _say));

    expect(
      _paint,
      paints
        ..rrect(rrect: _bar(3, 44, 3))
        ..rrect(rrect: _bar(53, 44, 3)),
    );
  });

  testWidgets('no values keep the room', (tester) async {
    await _show(tester, const ZBars(values: [], describe: _say));

    expect(tester.getSize(find.byType(ZBars)).height, 130);
  });

  testWidgets('a usual amount above all bars sets the top', (tester) async {
    await _show(
      tester,
      const ZBars(
        values: [10],
        usual: UsualRange(15, 20),
        bleed: 18,
        describe: _say,
      ),
    );

    expect(
      _paint,
      paints
        ..rect(
          rect: const Rect.fromLTWH(-18, 0, 136, 32.5),
          color: ChartPalette.band,
        )
        ..rrect(rrect: _bar(28, 44, 65)),
    );
  });

  testWidgets('18 bars fit on a narrow phone', (tester) async {
    await pumpZ(
      tester,
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 30),
        child: ZBars(
          values: List.filled(18, 4),
          onSelected: (_) {},
          describe: _say,
        ),
      ),
      size: const Size(320, 700),
    );

    const slot = 260 / 18;
    const width = slot - slot * 0.35;
    expect(_paint, paints..rrect(rrect: _bar((slot - width) / 2, width, 130)));
    expect(tester.takeException(), isNull);
  });

  testWidgets('26 bars of 6 months fit and can each be picked', (tester) async {
    final picked = <int?>[];
    await pumpZ(
      tester,
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 30),
        child: ZBars(
          values: List.filled(26, 4),
          onSelected: picked.add,
          describe: _say,
        ),
      ),
      size: const Size(360, 700),
    );

    final chart = tester.getRect(find.byType(ZBars));
    final slot = chart.width / 26;
    for (var i = 0; i < 26; i++) {
      await tester.tapAt(
        Offset(chart.left + slot * (i + 0.5), chart.center.dy),
      );
    }

    expect(picked, List.generate(26, (i) => i));
    expect(chart.height, greaterThanOrEqualTo(44));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the chosen span is orange until a bar is picked', (
    tester,
  ) async {
    await _show(
      tester,
      const ZBars(values: [1, 1], highlighted: {1}, describe: _say),
    );

    expect(
      _paint,
      paints
        ..rrect(color: ChartPalette.bar)
        ..rrect(color: _z.accent),
    );

    await _show(
      tester,
      const ZBars(
        values: [1, 1],
        highlighted: {1},
        selected: 0,
        describe: _say,
      ),
    );

    expect(
      _paint,
      paints
        ..rrect(color: _z.accent)
        ..rrect(color: ChartPalette.bar),
    );
  });

  testWidgets('on orange the chosen span is white', (tester) async {
    await _show(
      tester,
      const ZBars(
        values: [1],
        highlighted: {0},
        onOrange: true,
        describe: _say,
      ),
    );

    expect(_paint, paints..rrect(color: _z.card));
  });

  testWidgets('columns carry texts inside and below', (tester) async {
    await _show(
      tester,
      const ZBars(
        values: [1, 100],
        inside: ['1', '100'],
        below: ['8 Dec', 'Today'],
        describe: _say,
      ),
      width: 200,
    );

    // The short column has its number above itself.
    expect(
      _paint,
      paints
        ..rrect()
        ..paragraph()
        ..rrect()
        ..paragraph(),
    );
    expect(find.text('Today'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('bar 0, bar 1')), findsOneWidget);
  });
}
