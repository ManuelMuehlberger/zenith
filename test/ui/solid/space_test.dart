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

  test('only an equal pose is the same', () {
    final pose = Pose.move(1, 2, 3) * Pose.turnY(.5);

    expect(pose.same(Pose.move(1, 2, 3) * Pose.turnY(.5)), isTrue);
    expect(pose.same(Pose.move(1, 2, 3)), isFalse);
    expect(pose.same(pose.moved(0, 0, .1)), isFalse);
  });

  test('a shadow falls away from the sun', () {
    final camera = Camera(
      eye: const Vec(0, 5, 10),
      target: const Vec(0, 0, 0),
      focus: 100,
      middle: Offset.zero,
    );
    const sun = Vec(-1, 1, 0);

    expect(
      camera.fallen(const Vec(0, 2, 0), 0, sun),
      camera.project(const Vec(2, 0, 0)),
    );
    // On the floor it lies where the point is.
    expect(
      camera.fallen(const Vec(1, 0, 0), 0, sun),
      camera.project(const Vec(1, 0, 0)),
    );
  });

  test('something small is laid flat where it is seen', () {
    final camera = Camera(
      eye: const Vec(0, 2, 10),
      target: const Vec(0, 0, 0),
      focus: 300,
      middle: const Offset(100, 80),
    );
    final pose = Pose.turnY(.5) * Pose.move(1, 0, 0);
    const at = Offset(.4, -.2);
    final place = camera.flatAround(pose, at);
    Offset seen(Offset of) => Offset(
      place[0] * of.dx + place[4] * of.dy + place[12],
      place[1] * of.dx + place[5] * of.dy + place[13],
    );
    void near(Offset of, double by) {
      final right = camera.project(pose.point(Vec(of.dx, -of.dy, 0)));
      expect((seen(of) - right).distance, lessThan(by));
    }

    near(at, 1e-9);
    near(at + const Offset(.1, .1), .1);
    // Nothing gets narrower into the depth.
    expect((place[3], place[7], place[15]), (0, 0, 1));
  });
}
