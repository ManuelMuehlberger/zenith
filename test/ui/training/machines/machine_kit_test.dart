import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/ui/solid/space.dart';
import 'package:zenith/ui/training/machines/lock_motion.dart';
import 'package:zenith/ui/training/machines/machine_kit.dart';

/// The parts of [kit], and the block around each of them.
List<(Vec low, Vec high)> _around(MachineKit kit) => [
  for (final part in MovingGroup(kit, (_) => Pose.none).solids.parts)
    () {
      final corners = [
        for (final corner in part.mesh.corners) part.pose.point(corner),
      ];
      double most(double Function(Vec corner) of) =>
          corners.map(of).reduce((a, b) => a > b ? a : b);
      return (
        Vec(-most((c) => -c.x), -most((c) => -c.y), -most((c) => -c.z)),
        Vec(most((c) => c.x), most((c) => c.y), most((c) => c.z)),
      );
    }(),
];

void _expectBlock(
  (Vec, Vec) block,
  (double, double, double) low,
  (double, double, double) high,
) {
  for (final (is_, should) in [(block.$1, low), (block.$2, high)]) {
    expect(is_.x, closeTo(should.$1, .02));
    expect(is_.y, closeTo(should.$2, .02));
    expect(is_.z, closeTo(should.$3, .02));
  }
}

void main() {
  test('each part stands where it is put', () {
    final parts = _around(
      MachineKit(PickerTones.light)
        ..block(1, 2, 3, (2, 1, .5))
        ..beam((0, 0), (4, 0), wide: .4, deep: .6)
        ..rod((0, 0), (0, 3), radius: .1)
        ..pin((1, 1), 2, -1, .5)
        ..across((0, 0), -1, 1, wide: .4)
        ..cushion((0, 0), (2, 0), wide: 1, thick: .4),
    );

    _expectBlock(parts[0], (0, 1.5, 2.75), (2, 2.5, 3.25));
    _expectBlock(parts[1], (-.2, -.2, -.3), (4.2, .2, .3));
    _expectBlock(parts[2], (-.1, 0, -.1), (.1, 3, .1));
    _expectBlock(parts[3], (.5, .5, -1), (1.5, 1.5, 2));
    _expectBlock(parts[4], (-.2, -.2, -1), (.2, .2, 1));
    _expectBlock(parts[5], (0, -.2, -.5), (2, .2, .5));
  });

  test('equal parts share one surface', () {
    final kit = MachineKit(PickerTones.light)
      ..block(0, 0, 0, (2, 1, .5))
      ..block(4, 0, 0, (2, 1, .5))
      ..block(0, 0, 0, (2, 1, .6));
    final parts = MovingGroup(kit, (_) => Pose.none).solids.parts;

    expect(parts[1].mesh, same(parts[0].mesh));
    expect(parts[2].mesh, isNot(same(parts[0].mesh)));
  });

  test('parts can be put together in a pose of their own', () {
    final parts = _around(
      MachineKit(PickerTones.light)
        ..within(Pose.move(5, 0, 0), () {})
        ..block(0, 0, 0, (1, 1, 1)),
    );
    final kit = MachineKit(PickerTones.light);
    kit
      ..within(
        Pose.move(5, 0, 0),
        () =>
            kit.within(Pose.move(0, 1, 0), () => kit.block(0, 0, 0, (1, 1, 1))),
      )
      ..block(0, 0, 0, (1, 1, 1));

    _expectBlock(parts.single, (-.5, -.5, -.5), (.5, .5, .5));
    _expectBlock(_around(kit).first, (4.5, .5, -.5), (5.5, 1.5, .5));
    _expectBlock(_around(kit).last, (-.5, -.5, -.5), (.5, .5, .5));
  });

  test('only what lies upon other parts counts as nearer', () {
    final kit = MachineKit(PickerTones.light);
    kit
      ..upon(() => kit.block(0, 0, 0, (1, 1, 1)))
      ..block(0, 0, 0, (1, 1, 1));

    final parts = MovingGroup(kit, (_) => Pose.none).solids.parts;
    expect(parts.first.nearer, greaterThan(0));
    expect(parts.last.nearer, 0);
  });

  test('the room of a peg is told in the size of its plates', () {
    final peg = Peg(pose: (_) => Pose.none, long: 2.25, scale: .5);

    expect(peg.pose(LockMotion()).at.x, 0);
    expect(peg.room, closeTo(4, 1e-9));
  });

  test('a cushion has the rubber of the appearance', () {
    double red(PickerTones tones) => MovingGroup(
      MachineKit(tones)..cushion((0, 0), (2, 0), wide: 1),
      (_) => Pose.none,
    ).solids.parts.single.stuff.red;

    // Lighter, as it stands on a dark sheet.
    expect(red(PickerTones.dark), greaterThan(red(PickerTones.light)));
  });
}
