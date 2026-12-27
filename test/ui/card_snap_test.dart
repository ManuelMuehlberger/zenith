import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/card_snap.dart';

void main() {
  // Three cards of 322 on a screen of 390, as on Home.
  const physics = CardSnapPhysics(stride: 332, count: 3, first: -22);

  FixedScrollMetrics at(double pixels) => FixedScrollMetrics(
    minScrollExtent: 0,
    maxScrollExtent: 620,
    pixels: pixels,
    viewportDimension: 390,
    axisDirection: AxisDirection.right,
    devicePixelRatio: 2,
  );

  double rest(double pixels, double velocity) {
    final simulation = physics.createBallisticSimulation(at(pixels), velocity);
    return simulation == null ? pixels : simulation.x(10);
  }

  test('a swipe goes to the next card, never further', () {
    expect(rest(40, 900), closeTo(310, 1));
    expect(rest(330, 5000), closeTo(620, 1));
    expect(rest(300, -900), closeTo(0, 1));
  });

  test('without speed the nearest card comes', () {
    expect(rest(120, 0), closeTo(0, 1));
    expect(rest(200, 0), closeTo(310, 1));
    expect(physics.createBallisticSimulation(at(310), 0), isNull);
  });

  test('keeps its cards under another scroll behaviour', () {
    final applied = physics.applyTo(const ClampingScrollPhysics());
    expect((applied.stride, applied.count, applied.first), (332, 3, -22));
  });

  test('a row takes the new physics when its cards change', () {
    bool takes({double stride = 332, int count = 3, double first = -22}) =>
        CardSnapPhysics(
          stride: stride,
          count: count,
          first: first,
        ).shouldUpdate(physics);

    expect(takes(), isFalse);
    expect(takes(count: 4), isTrue);
    expect(takes(stride: 300), isTrue);
    expect(takes(first: -10), isTrue);
  });
}
