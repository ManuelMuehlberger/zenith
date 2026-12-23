import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/insights/weight_graphs.dart';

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
}
