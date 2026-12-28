import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/ui/solid/mesh_cut.dart';

/// Two triangles that share the side from (0, 0) to ([wide], [high]).
MeshCut _cut(double wide, double high, double longest) => MeshCut(
  Float32List.fromList([0, 0, 0, wide, 0, 0, wide, high, 0, 0, high, 0]),
  Float32List.fromList([
    for (var i = 0; i < 4; i++) ...[0, 0, 1],
  ]),
  longest,
);
final _square = Uint16List.fromList([0, 1, 2, 0, 2, 3]);

/// Twice the room of all triangles. One that is turned over takes from it.
double _room(Float32List points, Uint16List triangles) {
  var sum = 0.0;
  for (var i = 0; i < triangles.length; i += 3) {
    double x(int k) => points[triangles[i + k] * 3];
    double y(int k) => points[triangles[i + k] * 3 + 1];
    final room = (x(1) - x(0)) * (y(2) - y(0)) - (x(2) - x(0)) * (y(1) - y(0));
    expect(room, greaterThan(0));
    sum += room;
  }
  return sum;
}

void main() {
  test('nothing is cut when every side is short', () {
    final cut = _cut(1, 1, 2);

    expect(cut.halved(_square), isNull);
    expect(cut.points, hasLength(12));
  });

  test('a side of two triangles is cut in one place', () {
    final cut = _cut(1, 1, 1.2);

    final all = cut.halved(_square)!;

    expect(all, hasLength(4 * 3));
    expect(cut.points, hasLength(5 * 3));
    expect(cut.points.sublist(12), [.5, .5, 0]);
    expect(cut.facing.sublist(12), [0, 0, 1]);
    expect(_room(cut.points, all), closeTo(2, 1e-6));
  });

  test('two or three long sides leave no gap', () {
    for (final (wide, high, triangles) in [(3.0, 1.0, 6), (3.0, 3.0, 8)]) {
      final cut = _cut(wide, high, 2);

      final all = cut.halved(_square)!;

      expect(all, hasLength(triangles * 3));
      expect(_room(cut.points, all), closeTo(2 * wide * high, 1e-5));
    }
  });
}
