import 'dart:math';
import 'dart:ui' show Offset;

import '../../../theme/palettes.dart';
import '../../solid/mesh.dart';
import '../../solid/space.dart';
import '../solid_plates.dart';
import 'lock_motion.dart';
import 'machine_kit.dart';

/// The ring on a bar that the first plate leans on.
final _collar = Mesh.turned(const [
  (.1, -.2, 0),
  (.5, -.2, .06),
  (.5, .06, .06),
  (.1, .06, 0),
], sides: 40);

/// One end of the Smith machine: a bar on two rods. When the bar turns, its
/// catch goes into one of the hooks behind it.
// policy: allow-public-api one of the machines of the plate picker
abstract final class SmithMachine {
  static const _gap = 1.15;
  static final _stand = Pose.move(-.7, .1, .2) * Pose.turnY(-.92);

  /// The two sides of the machine: how far away, and where the inside is.
  static const _sides = [(-4.0, 1.0), (-14.0, -1.0)];

  static Pose _bar(LockMotion motion) =>
      _stand.moved(0, .42 * (1 - motion.part(.5, .85)) - motion.give * .8, 0);

  static MachineModel model([PickerTones tones = PickerTones.light]) =>
      MachineModel(
        high: 300,
        eye: const Vec(0, 1.5, 16.6),
        target: const Vec(.1, .05, 0),
        goesOn: true,
        groups: [
          MovingGroup(_posts(tones), (_) => _stand),
          MovingGroup(_shaft(tones), _bar),
          for (final (z, inside) in _sides)
            MovingGroup(
              _catch(tones, inside),
              (motion) =>
                  _bar(motion).moved(0, 0, z + inside * .62) *
                  Pose.turnZ(-1.25 * (1 - motion.part(.1, .6))),
            ),
        ],
        peg: const Peg(pose: _bar, long: 3.3, start: .02),
      );

  static MachineKit _posts(PickerTones tones) {
    final kit = MachineKit(tones);
    for (final (z, inside) in _sides) {
      final hooks = z + inside * .62;
      kit
        ..block(-1.75, 0, z, (.75, 16, .75))
        ..rod((0, -8), (0, 8), z: z, radius: .17)
        ..block(-1.32, 0, hooks - inside * .16, (
          .3,
          16,
          .2,
        ), stuff: Coat.board);
      for (var i = -5; i < 6; i++) {
        kit.within(Pose.move(0, i * _gap, 0), () => _hook(kit, hooks));
      }
    }
    return kit;
  }

  static void _hook(MachineKit kit, double z) => kit.sheet(
    const [
      Offset(-1.4, -.62),
      Offset(-.98, -.46),
      Offset(-.72, -.24),
      Offset(-.66, .12),
      Offset(-.82, .12),
      Offset(-.86, -.1),
      Offset(-1, -.17),
      Offset(-1.13, -.1),
      Offset(-1.16, .2),
      Offset(-1.4, .34),
    ],
    z,
    .24,
    stuff: Coat.frame,
  );

  static MachineKit _shaft(PickerTones tones) {
    final kit = MachineKit(tones)
      ..pin((0, 0), -15, -.2, .16)
      ..add(_collar, Pose.move(0, 0, -.1), Parts.steel);
    kit.upon(() {
      for (final (z, _) in _sides) {
        kit.rod((0, -.58), (0, .58), z: z, radius: .42, stuff: Coat.joint);
        for (final y in const [-.7, .58]) {
          kit.rod((0, y), (0, y + .12), z: z, radius: .35);
        }
      }
    });
    return kit;
  }

  /// The catch around the bar, with the pin that lies in the hook.
  static MachineKit _catch(PickerTones tones, double inside) =>
      MachineKit(tones)
        ..sheet(
          const [
            Offset(.3, .3),
            Offset(-.2, .34),
            Offset(-.86, .62),
            Offset(-1.14, .3),
            Offset(-1.16, .02),
            Offset(-.86, .02),
            Offset(-.72, .28),
            Offset(-.3, -.3),
            Offset(.3, -.3),
          ],
          inside * .24,
          .2,
        )
        ..pin((-1, 0), inside * .11 - .25, inside * .11 + .25, .115);
}

/// A bar with one end in a holder on the floor, for rows, presses and squats.
/// It has no lock. A clip keeps the plates on its free end.
// policy: allow-public-api one of the machines of the plate picker
abstract final class FloorBar {
  static const _ground = -2.75;
  static const _long = 6.9;
  static final _stand = Pose.move(4.45, _ground, -3.9) * Pose.turnY(-2.57);

  static Pose _bar(LockMotion motion) =>
      _stand.moved(0, 1.2, 0) * Pose.turnZ(.33 - motion.give * .12);

  static MachineModel model([PickerTones tones = PickerTones.light]) =>
      MachineModel(
        high: 260,
        eye: const Vec(0, 3.8, 19.4),
        target: const Vec(0, .6, 0),
        floor: _ground,
        groups: [
          MovingGroup(_holder(tones), (_) => _stand),
          MovingGroup(_shaft(tones), _bar),
        ],
        peg: Peg(
          pose: (motion) =>
              _bar(motion).moved(_long, 0, 0) * Pose.turnY(pi / 2),
          long: 4.1,
          start: .02,
          clip: true,
        ),
      );

  static MachineKit _holder(PickerTones tones) {
    final kit = MachineKit(tones)
      ..block(0, .1, 0, (3.4, .16, 3.4), stuff: Coat.board)
      ..rod((0, .18), (0, .52), radius: .42, stuff: Coat.joint)
      ..pin((0, 1.2), -.68, .68, .15);
    for (final x in const [-1.25, 1.25]) {
      for (final z in const [-1.25, 1.25]) {
        kit.rod((x, .17), (x, .27), z: z, radius: .14);
      }
    }
    for (final z in const [-.46, .46]) {
      kit.block(0, 1.05, z, (.8, 1.05, .16), stuff: Parts.accent);
    }
    return kit;
  }

  static MachineKit _shaft(PickerTones tones) {
    const at = 4.7;
    final kit = MachineKit(tones)
      ..rod((-.2, 0), (2.4, 0), radius: .33, stuff: Coat.joint)
      ..rod((2.4, 0), (_long - .2, 0), radius: .145)
      ..block(at, 0, 0, (.5, .62, .6), stuff: Coat.joint)
      ..add(
        _collar,
        Pose.move(_long - .1, 0, 0) * Pose.turnY(pi / 2),
        Parts.steel,
      )
      ..pin((at + .05, .58), -1, 1, .1);
    for (final z in const [-1.0, 1.0]) {
      kit.rod(
        (at - .55, .62),
        (at + .75, .62),
        z: z,
        radius: .16,
        stuff: Parts.accent,
      );
    }
    return kit;
  }
}
