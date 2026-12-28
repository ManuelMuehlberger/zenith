import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/ui/solid/light.dart';
import 'package:zenith/ui/solid/mesh.dart';
import 'package:zenith/ui/solid/sight.dart';
import 'package:zenith/ui/solid/space.dart';

final _camera = Camera(
  eye: const Vec(3, 2, 10),
  target: const Vec(0, 0, 0),
  focus: 200,
  middle: const Offset(100, 80),
);
final _mesh = Mesh.block(2, 1, 1, corner: .1, edge: .03);
final _pose = Pose.move(.5, -.2, 1) * Pose.turnY(.4) * Pose.turnZ(.2);
final _points = _mesh.points.length ~/ 3;

Vec _at(Float32List of, int i) => Vec(of[i * 3], of[i * 3 + 1], of[i * 3 + 2]);

void main() {
  final places = Float32List((_points + 2) * 2);
  final deep = Float32List(_points + 2);
  placePoints(_mesh, _pose, _camera, places, deep, 2);

  test('points stand where the camera sees them', () {
    for (var i = 0; i < _points; i++) {
      final way = _pose.point(_at(_mesh.points, i)) - _camera.eye;
      final far = way.dot(_camera.ahead);
      final scale = _camera.focus / far;

      expect(deep[i + 2], closeTo(far, 1e-4));
      expect(
        places[(i + 2) * 2],
        closeTo(100 + way.dot(_camera.right) * scale, 1e-3),
      );
      expect(
        places[(i + 2) * 2 + 1],
        closeTo(80 - way.dot(_camera.up) * scale, 1e-3),
      );
    }
    expect(places.take(4), everyElement(0));
  });

  test('only what turns to the viewer is kept, with its light', () {
    final seen = Uint16List(_mesh.outwards.length + 3);
    final end = keepFacing(_mesh.outwards, places, seen, start: 2, from: 3);
    expect(end, inExclusiveRange(3, seen.length));
    expect(end % 3, 0);

    final stuff = Stuff(const Color(0xFF808080));
    final colours = Int32List(_points + 2);
    lightPoints(
      _mesh,
      _pose,
      stuff,
      _camera.eye,
      seen,
      colours,
      from: 3,
      to: end,
      start: 2,
    );
    for (final place in seen.sublist(3, end)) {
      final facing = _pose.direction(_at(_mesh.facing, place - 2)).unit;
      final away = _camera.eye - _pose.point(_at(_mesh.points, place - 2));
      expect(
        colours[place],
        Light.colour(stuff, facing, away.unit).toSigned(32),
      );
    }
    final named = seen.sublist(3, end).toSet();
    for (var i = 0; i < colours.length; i++) {
      if (!named.contains(i)) expect(colours[i], 0);
    }
  });

  test('the far ones come first', () {
    final random = Random(4);
    final far = Float32List.fromList([
      for (var i = 0; i < 3000; i++) random.nextDouble() * 30 - 5,
    ]);

    final order = farFirst(far);

    expect(order.toSet(), hasLength(far.length));
    for (var i = 1; i < order.length; i++) {
      // Nothing smaller than a step of the way can be told apart.
      expect(
        far[order[i - 1]],
        greaterThanOrEqualTo(far[order[i]] - 30 / 65535),
      );
    }
  });

  test('equally far ones stay as they were', () {
    expect(farFirst(Float32List.fromList([2, 2, 2])), [0, 1, 2]);
    expect(farFirst(Float32List.fromList([1, 3, 1, 3])), [1, 3, 0, 2]);
    expect(farFirst(Float32List(0)), isEmpty);
  });

  test('triangles follow their order', () {
    expect(
      inOrder(
        Uint16List.fromList([0, 1, 2, 3, 4, 5]),
        Uint32List.fromList([1, 0]),
      ),
      [3, 4, 5, 0, 1, 2],
    );
  });
}
