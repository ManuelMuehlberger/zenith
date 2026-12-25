import 'dart:ui' show Offset;

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/ui/solid/outline.dart';

double _area(List<Offset> outline, List<int> triangles) {
  var sum = 0.0;
  for (var i = 0; i < triangles.length; i += 3) {
    final a = outline[triangles[i]];
    final b = outline[triangles[i + 1]] - a;
    final c = outline[triangles[i + 2]] - a;
    sum += (b.dx * c.dy - c.dx * b.dy) / 2;
  }
  return sum;
}

void main() {
  test('a shape with a notch is filled, and the notch is not', () {
    const hook = [
      Offset(0, 0),
      Offset(3, 0),
      Offset(3, 2),
      Offset(2, 2),
      Offset(2, 1),
      Offset(1, 1),
      Offset(1, 2),
      Offset(0, 2),
    ];

    final triangles = trianglesOf(hook);

    expect(triangles.length, 6 * 3);
    expect(_area(hook, triangles), closeTo(5, 1e-9));
  });

  test('round corners stay inside the outline', () {
    const square = [Offset(0, 0), Offset(1, 0), Offset(1, 1), Offset(0, 1)];

    final round = roundedOutline(square, .2);

    expect(round, hasLength(16));
    expect(round, isNot(contains(const Offset(1, 1))));
    for (final point in round) {
      expect(point.dx, inInclusiveRange(-1e-9, 1 + 1e-9));
      expect(point.dy, inInclusiveRange(-1e-9, 1 + 1e-9));
    }
    expect(_area(round, trianglesOf(round)), inInclusiveRange(.95, 1));
  });

  test('a line has no triangles', () {
    expect(trianglesOf(const [Offset.zero, Offset(1, 0)]), isEmpty);
    expect(
      trianglesOf(const [Offset.zero, Offset(1, 0), Offset(2, 0)]),
      isEmpty,
    );
  });
}
