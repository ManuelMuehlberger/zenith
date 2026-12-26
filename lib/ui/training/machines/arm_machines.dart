import 'dart:math';
import 'dart:ui' show Offset;

import '../../../theme/palettes.dart';
import '../../solid/space.dart';
import '../solid_plates.dart';
import 'lock_motion.dart';
import 'machine_kit.dart';

/// The seated calf raise: an arm over the knees. The lever at its side holds it
/// up.
// policy: allow-public-api one of the machines of the plate picker
abstract final class CalfRaise {
  static const _ground = -3.0;
  static const _hub = (3.2, .3);
  static const _leverWide = 1.62;

  /// Where the bar over the knees lies, seen from the foot of the lever.
  static const _bar = (-.75, 4.62);
  static final _stand = Pose.move(.2, .1, 0) * Pose.turnY(.5);

  static Pose _arm(LockMotion motion) =>
      _stand.moved(_hub.$1, _hub.$2, 0) *
      Pose.turnZ(motion.give * .12 - .09 * (1 - motion.part(.5, .85)));

  static Pose _lever(LockMotion motion) =>
      _stand.moved(0, _ground + .2, _leverWide) *
      Pose.turnZ(-.17 * (1 - motion.part(.1, .5)));

  static MachineModel model([PickerTones tones = PickerTones.light]) =>
      MachineModel(
        high: 304,
        eye: const Vec(0, 2.3, 18.4),
        target: const Vec(0, -.3, 0),
        floor: _ground - .25,
        groups: [
          MovingGroup(_frame(tones), (_) => _stand),
          MovingGroup(_beam(tones), _arm),
        ],
        inFront: MovingGroup(_catch(tones), _lever),
        peg: Peg(
          pose: (motion) => _arm(motion).moved(-1.05, .5, .28),
          long: 2.2,
          scale: .66,
        ),
        farPeg: Peg(
          pose: (motion) =>
              _arm(motion).moved(-1.05, .5, -.28) * Pose.turnY(pi),
          long: 2.2,
          scale: .66,
        ),
      );

  static MachineKit _frame(PickerTones tones) {
    final kit = MachineKit(tones)
      ..beam((-4.4, _ground), (4.2, _ground), wide: .5, deep: .6)
      ..across((-4.4, _ground), -1.6, 1.6, wide: .44)
      ..across((4.2, _ground), -1.6, 1.6, wide: .44)
      ..beam((-3, _ground), (-3, -.55), wide: .5, deep: .5)
      ..cushion((-4.3, -.2), (-1.9, -.2), wide: 1.9, thick: .56)
      ..beam((3.2, _ground), (3.2, -.2), wide: .5, deep: .5)
      ..block(.2, -1.73, 0, (.95, .26, 2.5), stuff: Coat.board)
      ..beam((.45, _ground), (.45, -1.9), wide: .4, deep: .5)
      ..across((0, _ground), .2, _leverWide, wide: .4);
    kit.upon(() {
      for (final x in const [-.12, .14, .4]) {
        kit.block(x, -1.59, 0, (.09, .06, 2.2), stuff: Coat.joint);
      }
    });
    return kit;
  }

  static MachineKit _beam(PickerTones tones) {
    final kit = MachineKit(tones)
      ..beam((0, 0), (-3.62, 1.5), wide: .44, deep: .44)
      ..beam((-3.95, 1.2), (-3.95, 1.55), wide: .34, deep: 1.4);
    for (final side in const [1.0, -1.0]) {
      kit
        ..cushion(
          (-4.45, .92),
          (-3.45, .92),
          wide: .98,
          thick: .58,
          z: side * .62,
        )
        ..upon(
          () => kit.pin(
            (-3.95, 1.56),
            side * .95,
            side * 1.36,
            .16,
            stuff: Parts.rubber(tones),
          ),
        )
        ..pin((-3.95, 1.56), side * .7, side * 1.86, .1)
        ..upon(() {
          kit
            ..pin((0, 0), side * .27, side * .45, .42)
            ..pin((-1.05, .5), side * .23, side * .4, .33);
        });
    }
    return kit;
  }

  static MachineKit _catch(PickerTones tones) {
    final (x, y) = _bar;
    return MachineKit(tones)
      ..pin((0, 0), -.16, .16, .22, stuff: Coat.joint)
      ..rod((0, 0), (x * .55 + .42, y * .62), radius: .1)
      ..rod((x * .55 + .42, y * .62), (x + .44, y + .1), radius: .1)
      ..rod((x + .44, y + .1), (x + .46, y + .62), radius: .1)
      ..rod((x + .46, y + .62), (x + .3, y + .9), radius: .1)
      ..rod(
        (x + .34, y + .82),
        (x - .02, y + 1.45),
        radius: .17,
        stuff: Parts.accent,
      )
      ..sheet(
        [
          for (final (dx, dy) in const [
            (.56, .22),
            (.3, .22),
            (.2, .0),
            (-.2, .0),
            (-.22, .14),
            (-.36, .14),
            (-.34, -.24),
            (.3, -.3),
            (.56, -.5),
          ])
            Offset(x + dx, y + dy),
        ],
        0,
        .26,
      );
  }
}

/// The arm of every other machine, close to where the plates go on.
// policy: allow-public-api one of the machines of the plate picker
abstract final class LoadedArm {
  static final _stand = Pose.move(1.15, .15, -.4) * Pose.turnY(-.8);

  static Pose _arm(LockMotion motion) =>
      _stand.moved(0, .3 * (1 - motion.part(.2, .6)) - motion.give * .5, 0);

  static MachineModel model([PickerTones tones = PickerTones.light]) =>
      MachineModel(
        high: 290,
        eye: const Vec(0, 1.4, 13.6),
        target: const Vec(.15, -.05, 0),
        goesOn: true,
        groups: [
          MovingGroup(_frame(tones), (_) => _stand),
          MovingGroup(_beam(tones), _arm),
        ],
        peg: const Peg(pose: _arm, long: 3.35, start: .05),
      );

  /// The post, and the stop that the arm lies on.
  static MachineKit _frame(PickerTones tones) => MachineKit(tones)
    ..block(0, 0, -1.6, (1.05, 14, 1.05))
    ..block(0, -1.42, -.85, (1, .5, .7), stuff: Coat.joint)
    ..block(0, -1.05, -.72, (.8, .26, .5), stuff: Parts.rubber(tones));

  static MachineKit _beam(PickerTones tones) {
    final kit = MachineKit(tones)
      ..block(0, 2.62, -.62, (1, 7, .5))
      ..block(0, 0, -.3, (1.25, 1.25, .16), stuff: Parts.rubber(tones))
      ..pin((0, 0), -.22, -.02, .46, stuff: Parts.accent);
    kit.upon(() {
      for (final x in const [-.44, .44]) {
        for (final y in const [-.44, .44]) {
          kit.pin((x, y), -.24, -.14, .09);
        }
      }
    });
    return kit;
  }
}
