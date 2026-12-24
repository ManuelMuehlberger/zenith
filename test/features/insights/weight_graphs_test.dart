import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/insights/weight_graphs.dart';
import 'package:zenith/theme/zenith_tokens.dart';

import 'insights_harness.dart';

Finder _paintIn(Type type) =>
    find.descendant(of: find.byType(type), matching: find.byType(CustomPaint));

void main() {
  testWidgets('draws the small ruler as high as its labels', (tester) async {
    await pumpCard(
      tester,
      const SmallRuler(value: 78.4, earlier: [76.8, 77.9]),
    );
    expect(tester.getSize(_paintIn(SmallRuler)).height, 66);
    expect(_paintIn(SmallRuler), paints..rrect());

    await pumpCard(
      tester,
      const SmallRuler(value: 78.4, earlier: []),
      textScale: 2,
    );
    expect(tester.getSize(_paintIn(SmallRuler)).height, 82);
  });

  testWidgets('draws a line through the entries with a dot', (tester) async {
    for (final values in [
      [76.8, 77.2, 78.4],
      [78.4],
      [78.4, 78.4],
    ]) {
      await pumpCard(tester, WeightLine(values: values));

      expect(_paintIn(WeightLine), paints..circle(radius: 6));
    }
    await pumpCard(tester, const WeightLine(values: []));

    expect(_paintIn(WeightLine), paintsNothing);
  });

  testWidgets('draws the history with its first weight', (tester) async {
    await pumpCard(
      tester,
      const WeightHistoryLine(
        days: [0, 10, 40],
        values: [70, 72, 71],
        first: '70.0 kg',
      ),
    );

    // The first dot, the one between and the last.
    expect(
      _paintIn(WeightHistoryLine),
      paints
        ..path()
        ..circle(radius: 2.6)
        ..circle(radius: 4)
        ..circle(radius: 6)
        ..paragraph(),
    );
  });

  test('places entries by time, without dots beyond 40', () {
    WeightHistoryPainter painter(int count) => WeightHistoryPainter(
      days: [0, 1, for (var i = 2; i < count; i++) i * 10],
      values: [for (var i = 0; i < count; i++) 70.0 + i % 2],
      first: '70.0 kg',
      colors: ZColors.light,
      scaler: TextScaler.noScaling,
    );

    final at = painter(3).points(146);
    expect((at.first.dx, at.last.dx), (4, 140));
    expect(at[1].dx, closeTo(10.8, 0.01));
    expect((at.first.dy, at[1].dy), (48, 6));
    expect(painter(40).hasDots, isTrue);
    expect(painter(41).hasDots, isFalse);
  });
}
