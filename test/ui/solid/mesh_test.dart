import 'dart:math';
import 'dart:ui' show Offset;

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/ui/solid/mesh.dart';
import 'package:zenith/ui/solid/space.dart';

/// The triangles of [mesh] as corners.
List<List<Vec>> _triangles(Mesh mesh) {
  Vec at(int i) =>
      Vec(mesh.points[i * 3], mesh.points[i * 3 + 1], mesh.points[i * 3 + 2]);
  return [
    for (var i = 0; i < mesh.outwards.length; i += 3)
      [for (var k = 0; k < 3; k++) at(mesh.outwards[i + k])],
  ];
}

/// The room inside. It is right only where every triangle turns the same way
/// and none is missing.
double _volume(Mesh mesh) => _triangles(mesh).fold(0, (sum, corners) {
  final [a, b, c] = corners;
  return sum +
      (a.x * (b.y * c.z - b.z * c.y) +
              a.y * (b.z * c.x - b.x * c.z) +
              a.z * (b.x * c.y - b.y * c.x)) /
          6;
});

void main() {
  test('only a ring can cover itself', () {
    final turned = Mesh.turned(const [(.5, -.2, 0), (.5, .2, 0)], sides: 24);

    expect(turned.tangled, isFalse);
    expect(Mesh.block(1, 1, 1).tangled, isFalse);
    expect(Mesh.ring(.5, .1).tangled, isTrue);
  });

  test('a part cut from a sheet is closed', () {
    final sheet = Mesh.sheet(
      const [
        Offset(0, 0),
        Offset(3, 0),
        Offset(3, 2),
        Offset(2, 2),
        Offset(2, 1),
        Offset(0, 1),
      ],
      .5,
      round: .001,
    );

    expect(_volume(sheet), closeTo(4 * .5, .01));
    expect(sheet.corners.first.z, -.25);
    expect(sheet.corners.last.z, .25);
  });

  test('fine triangles are short and leave the shape as it is', () {
    final block = Mesh.block(4, .5, 1, corner: .1, edge: .03, arc: 3, rim: 2);

    final fine = block.fine(1.1);

    expect(_volume(fine), closeTo(_volume(block), 1e-4));
    expect(fine.outwards.length, greaterThan(block.outwards.length));
    for (final corners in _triangles(fine)) {
      for (var k = 0; k < 3; k++) {
        final side = corners[k] - corners[(k + 1) % 3];
        expect(sqrt(side.dot(side)), lessThanOrEqualTo(1.1 + 1e-6));
      }
    }
  });

  test('short triangles stay as they are', () {
    final block = Mesh.block(1, 1, 1);

    expect(block.fine(5).outwards, block.outwards);
    expect(block.fine(5).points, block.points);
  });

  test('from behind every triangle is seen the other way round', () {
    final mesh = Mesh.block(1, 1, 1);

    expect(mesh.inwards.toSet(), mesh.outwards.toSet());
    expect(mesh.inwards, isNot(mesh.outwards));
  });

  test('its corners are those of the block around it', () {
    final corners = Mesh.block(4, 2, 1).corners;

    expect(corners, hasLength(8));
    expect(corners.map((corner) => corner.x).reduce(max), closeTo(2, 1e-6));
    expect(corners.map((corner) => corner.y).reduce(min), closeTo(-1, 1e-6));
  });
}
