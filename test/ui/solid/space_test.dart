import 'dart:math';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/ui/solid/space.dart';

Matcher _near(double x, double y, double z) => isA<Vec>()
    .having((v) => v.x, 'x', closeTo(x, 1e-9))
    .having((v) => v.y, 'y', closeTo(y, 1e-9))
    .having((v) => v.z, 'z', closeTo(z, 1e-9));

void main() {
  test('poses are applied from the inside out', () {
    final pose = Pose.move(1, 0, 0) * Pose.turnZ(pi / 2) * Pose.size(2);

    expect(pose.point(const Vec(1, 0, 0)), _near(1, 2, 0));
    expect(pose.direction(const Vec(1, 0, 0)), _near(0, 2, 0));
    expect(pose.moved(0, 1, 0).at, _near(-1, 0, 0));
  });

  test('a camera puts its target in the middle, and up is up', () {
    final camera = Camera(
      eye: const Vec(0, 0, 10),
      target: const Vec(0, 0, 0),
      focus: 100,
      middle: const Offset(50, 40),
    );

    expect(camera.project(const Vec(0, 0, 0)), const Offset(50, 40));
    expect(camera.project(const Vec(0, 1, 0)).dy, closeTo(30, 1e-9));
    expect(camera.project(const Vec(1, 0, 0)).dx, closeTo(60, 1e-9));
    final disc = camera.disc(Pose.none, 1).getBounds();
    expect(disc.width, closeTo(20, .2));
  });
}
