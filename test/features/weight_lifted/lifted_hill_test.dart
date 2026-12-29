import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/insights.dart';

import 'lifted_harness.dart';

void main() {
  test('the hill stands in layers and knows its months', () {
    final scene = liftedScene(Timeframe.months6, liftedMonths);
    final hill = scene.hill!;
    for (var x = 0.0; x <= 366; x += 30) {
      for (final layer in MountainLayer.values) {
        expect(
          hill.edgeAt(layer.index, x),
          lessThanOrEqualTo(hill.edgeAt(layer.index - 1, x)),
        );
      }
    }
    final count = hill.report.periods.length;
    expect(hill.rings, hasLength(count));
    expect(hill.rings.last.outer, closeTo(hill.radius, 4));
    expect(hill.span(0).$1, 0);
    expect(hill.span(count - 1).$2, closeTo(366, 0.01));
    expect(hill.periodAt(1), 0);
    expect(hill.periodAt(365), count - 1);
    expect(hill.onSun(hill.sun), isTrue);
    expect(hill.ringAt(hill.sun), 0);
    expect(hill.inSky(Offset(300, scene.wall.top)), isTrue);
  });
}
