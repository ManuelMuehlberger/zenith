import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/theme/zenith_tokens.dart';
import 'package:zenith/ui/charts/line.dart';

import '../../helpers/redesign_checks.dart';

const _z = ZColors.light;

StrengthPoint _at(int day, double percent) =>
    StrengthPoint(date: DateTime(2026, 12, day), percent: percent);

Future<void> _show(WidgetTester tester, Widget line, {double scale = 1}) =>
    pumpZ(tester, SizedBox(width: 250, child: line), textScale: scale);

Finder get _paint =>
    find.descendant(of: find.byType(ZLine), matching: find.byType(CustomPaint));

ZLine _line(
  List<StrengthPoint> points, {
  bool axes = true,
  DateTime? from,
  List<List<StrengthPoint>> others = const [],
  int? selected,
  ValueChanged<int?>? onSelected,
}) => ZLine(
  points: points,
  highlightFrom: from ?? DateTime(2027),
  others: others,
  axes: axes,
  selected: selected,
  onSelected: onSelected,
  describe: (index) => 'point $index',
  semanticLabel: 'Strength',
);

void main() {
  testWidgets('the axis ends at the next 20 percent', (tester) async {
    await _show(tester, _line([_at(1, 0), _at(21, 30)]));

    // 30 of 40 percent: a quarter down, at the end of the plot.
    expect(_paint, paints..circle(x: 200, y: 37.5, radius: 7));
    expect(tester.getSize(find.byType(ZLine)).height, 178.25);
  });

  testWidgets('small gains still have 20 percent of axis', (tester) async {
    await _show(tester, _line([_at(1, 0), _at(21, 5)]));

    expect(_paint, paints..circle(x: 200, y: 112.5));
  });

  testWidgets('losses extend the axis down', (tester) async {
    await _show(tester, _line([_at(1, 0), _at(21, -10)]));

    // Between 20 and -20.
    expect(_paint, paints..circle(x: 200, y: 112.5));
  });

  testWidgets('one value is a dot, none draws nothing', (tester) async {
    await _show(tester, _line([_at(1, 8)], axes: false));

    expect(_paint, paints..circle(x: 250, y: 75, radius: 6));

    await _show(tester, _line(const []));

    expect(_paint, isNot(paints..circle()));
  });

  testWidgets('equal values run through the middle', (tester) async {
    await _show(tester, _line([_at(1, 4), _at(21, 4)], axes: false));

    expect(_paint, paints..circle(x: 250, y: 75));
  });

  testWidgets('the part since the start of the span is orange', (tester) async {
    await _show(
      tester,
      _line(
        [_at(1, 0), _at(11, 10), _at(21, 20)],
        axes: false,
        from: DateTime(2026, 12, 11),
        others: [
          [_at(1, 0), _at(21, 5)],
        ],
      ),
    );

    expect(
      _paint,
      paints
        ..path(color: ChartTones.light.usual)
        ..path(color: ChartTones.light.bar)
        ..path(color: _z.accent),
    );
  });

  testWidgets('on dark the lines are lighter, also after a change', (
    tester,
  ) async {
    final line = SizedBox(
      width: 250,
      child: _line(
        [_at(1, 0), _at(21, 20)],
        axes: false,
        others: [
          [_at(1, 0), _at(21, 5)],
        ],
      ),
    );
    await pumpZ(tester, line);
    await pumpZ(tester, line, dark: true);
    await tester.pumpAndSettle();

    expect(
      _paint,
      paints
        ..path(color: ChartTones.dark.usual)
        ..path(color: ChartTones.dark.bar),
    );
  });

  testWidgets('dragging picks the nearest point', (tester) async {
    int? picked;
    await _show(
      tester,
      _line([
        _at(1, 0),
        _at(11, 10),
        _at(21, 20),
      ], onSelected: (index) => picked = index),
    );

    await tester.tapAt(
      tester.getTopLeft(find.byType(ZLine)) + const Offset(90, 20),
    );

    expect(picked, 1);
  });

  testWidgets('large text makes room for its labels', (tester) async {
    await _show(tester, _line([_at(1, 0), _at(21, 120)]), scale: 2);

    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(ZLine)).height, 150 + 12 + 32.5);
  });

  testWidgets('years stand below more than 18 months', (tester) async {
    await _show(
      tester,
      _line([
        StrengthPoint(date: DateTime(2023, 3), percent: 0),
        StrengthPoint(date: DateTime(2026, 12), percent: 40),
      ]),
    );

    // Three percent labels and the years 2024, 2025 and 2026, no months.
    var labels = paints;
    for (var i = 0; i < 6; i++) {
      labels = labels..paragraph();
    }
    expect(_paint, labels);
    expect(_paint, isNot(labels..paragraph()));
  });

  testWidgets('folds a long break as high as the line', (tester) async {
    StrengthPoint on(int month, double percent) =>
        StrengthPoint(date: DateTime(2026, month), percent: percent);
    for (final (points, until) in [
      ([on(1, 0), on(2, 10), on(9, 20), on(10, 30)], DateTime(2026, 10)),
      ([on(1, 0), on(2, 10)], DateTime(2026, 10)),
    ]) {
      await _show(
        tester,
        ZLine(
          points: points,
          highlightFrom: DateTime(2027),
          axes: false,
          onDark: true,
          until: until,
          trained: [for (final point in points) point.date],
          semanticLabel: 'Strength',
        ),
      );

      expect(_paint, paints..path(color: ChartPalette.foldLineShade));
      expect(tester.takeException(), isNull);
    }
  });
}
