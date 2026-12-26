import 'dart:math';
import 'dart:ui' show Offset;

import '../../../theme/palettes.dart';
import '../../solid/space.dart';
import '../solid_plates.dart';
import 'lock_motion.dart';
import 'machine_kit.dart';

/// The rolls of a sled on both sides of the tube at [z].
void _wheels(MachineKit kit, List<double> places, double z) {
  for (final x in places) {
    for (final side in const [-1.0, 1.0]) {
      kit.upon(
        () => kit.pin(
          (x, .22),
          z + side * .19,
          z + side * .27,
          .28,
          stuff: Parts.rubber(kit.tones),
        ),
      );
    }
  }
}

/// The leg press: a sled on rails that rise at 45°. The two handles at the seat
/// sit on tubes along the rails, and each tube turns a catch under the sled.
// policy: allow-public-api one of the machines of the plate picker
abstract final class LegPress {
  static const _ground = -3.2;
  static const _half = 1.35;
  static const _locked = 3.72;
  static const _stop = 2.8;
  static final _stand = Pose.move(-.05, .15, 0) * Pose.turnY(.5);

  /// A place [u] up the rails and [n] away from them.
  static Spot _at(double u, double n) =>
      (-1.35 + (u - n) * sqrt1_2, -2.35 + (u + n) * sqrt1_2);

  static Pose _sled(LockMotion motion) {
    final (x, y) = _at(
      _locked + .32 * (1 - motion.part(.45, .8)) - motion.give * .6,
      .06,
    );
    return _stand.moved(x, y, 0) * Pose.turnZ(pi / 4);
  }

  /// The tube on the [side] 1 or -1.
  static Pose _tube(LockMotion motion, double side) {
    final (x, y) = _at(0, -.04);
    return _stand.moved(x, y, side * 1.02) *
        Pose.turnZ(pi / 4) *
        Pose.turnX(side * .62 * (1 - motion.part(.1, .5)));
  }

  static MachineModel model([PickerTones tones = PickerTones.light]) =>
      MachineModel(
        high: 300,
        eye: const Vec(0, 2.7, 21.6),
        target: const Vec(0, -.05, 0),
        floor: _ground - .27,
        groups: [
          MovingGroup(_frame(tones), (_) => _stand),
          MovingGroup(_slide(tones), _sled),
          for (final side in const [1.0, -1.0])
            MovingGroup(_catch(tones, side), (motion) => _tube(motion, side)),
        ],
        peg: Peg(
          pose: (motion) => _sled(motion).moved(1.75, .85, _half + .1),
          long: 2.1,
          scale: .8,
        ),
        farPeg: Peg(
          pose: (motion) =>
              _sled(motion).moved(1.75, .85, -_half - .1) * Pose.turnY(pi),
          long: 2.1,
          scale: .8,
        ),
      );

  static MachineKit _frame(PickerTones tones) {
    final kit = MachineKit(tones);
    for (final side in const [1.0, -1.0]) {
      final z = side * _half;
      kit
        ..beam((-5.2, _ground), (4.9, _ground), z: z)
        ..beam(_at(.1, -.26), _at(8.4, -.26), z: z, wide: .38, deep: .34)
        ..rod(_at(.1, .06), _at(8.3, .06), z: z)
        ..beam((4.55, _ground), (4.55, _at(8.3, -.3).$2 - .15), z: z)
        ..beam((-4, _ground), (-4, -1.6), z: z * .55, wide: .34, deep: .34);
      for (final x in const [-5.2, 4.9]) {
        kit.upon(() {
          kit.pin(
            (x, _ground),
            z + side * .21,
            z + side * .33,
            .26,
            stuff: Parts.rubber(tones),
          );
        });
      }
      _stops(kit, side);
      kit.within(_tubeRests(side), () {
        for (final u in const [.25, _locked - .75]) {
          kit.upon(
            () => kit.rod((u, 0), (u + .22, 0), radius: .14, stuff: Coat.joint),
          );
        }
      });
    }
    for (final spot in [
      (-5.2, _ground),
      (4.9, _ground),
      _at(8.4, -.1),
      _at(.1, -.45),
    ]) {
      kit.across(spot, -_half, _half);
    }
    return kit
      ..cushion((-2.35, -2.3), (-5, -.15), wide: 1.9, thick: .56)
      ..cushion((-4.65, -.05), (-5.45, .6), wide: 1.3)
      ..cushion((-2.5, -2.55), (-1.2, -2.28), wide: 1.8, thick: .46);
  }

  static Pose _tubeRests(double side) {
    final (x, y) = _at(0, -.04);
    return Pose.move(x, y, side * 1.02) * Pose.turnZ(pi / 4);
  }

  /// The rubber stops for a repetition that fails, in their row of holes.
  static void _stops(MachineKit kit, double side) {
    kit.upon(() {
      for (var i = 0; i < 6; i++) {
        kit.pin(
          _at(.75 + i * .3, -.32),
          side * _half + .15,
          side * _half + .19,
          .055,
          stuff: Parts.rubber(kit.tones),
        );
      }
    });
    final (x, y) = _at(_stop - .31, .02);
    kit.block(
      x,
      y,
      side * _half,
      (.24, .62, .46),
      stuff: Parts.rubber(kit.tones),
      turn: pi / 4,
    );
  }

  /// Built with x up the rails and y away from them.
  static MachineKit _slide(PickerTones tones) {
    final kit = MachineKit(tones)
      ..block(0, 2.08, 0, (.26, 2.65, 2.75), stuff: Coat.board);
    kit.upon(() {
      for (var i = 0; i < 6; i++) {
        kit.block(-.15, 1 + i * .42, 0, (.08, .1, 2.35), stuff: Coat.joint);
      }
    });
    for (final side in const [1.0, -1.0]) {
      final z = side * _half;
      kit
        ..beam((0, .3), (2.5, .3), z: z, wide: .36, deep: .34)
        ..beam((.05, .3), (.05, .95), z: z, wide: .34, deep: .3)
        ..beam((.15, 2.7), (1.9, .45), z: z * .72, wide: .3, deep: .3)
        ..beam((1.75, .3), (1.75, .95), z: z, wide: .44, deep: .34)
        ..block(-.08, .42, side * .3, (.3, 1.35, .16), stuff: Parts.steel)
        ..block(-.08, -.14, side * .45, (.3, .26, .46), stuff: Parts.steel)
        ..upon(() => kit.pin((1.75, .85), z + side * .18, z + side * .22, .4));
      _wheels(kit, const [.3, 2.2], z);
    }
    return kit..across((2.2, .3), -_half, _half, wide: .4);
  }

  /// A tube with its handle and its catch. x runs up the rails.
  static MachineKit _catch(PickerTones tones, double side) => MachineKit(tones)
    ..rod((-.8, 0), (_locked - .3, 0), radius: .085)
    ..rod((-.78, 0), (-.78, 1.2), radius: .075)
    ..rod((-.78, 1.1), (-.78, 1.78), radius: .15, stuff: Parts.accent)
    ..block(_locked - .36, .02, -side * .29, (
      .26,
      .26,
      .62,
    ), stuff: Parts.accent);
}

/// The hack squat: a steep sled with cushions. A hook on each side hangs on a
/// pin of the frame, and the handle at the shoulder turns it.
// policy: allow-public-api one of the machines of the plate picker
abstract final class HackSquat {
  static const _ground = -3.4;
  static const _half = 1.25;
  static const _steep = 1.08;
  static const _locked = 2.44;
  static const _hook = 2.75;
  static const _stop = 1.05;
  static final _stand = Pose.move(-.4, 0, 0) * Pose.turnY(.5);

  static Spot _at(double u, double n) => (
    -1.7 + u * cos(_steep) - n * sin(_steep),
    -3.1 + u * sin(_steep) + n * cos(_steep),
  );

  static Pose _sled(LockMotion motion) {
    final (x, y) = _at(
      _locked + .38 * (1 - motion.part(.5, .85)) - motion.give * .5,
      .08,
    );
    return _stand.moved(x, y, 0) * Pose.turnZ(_steep);
  }

  static Pose _hooks(LockMotion motion, double side) =>
      _sled(motion).moved(_hook, .32, side * 1.74) *
      Pose.turnZ(-.62 * (1 - motion.part(.1, .55)));

  static MachineModel model([PickerTones tones = PickerTones.light]) =>
      MachineModel(
        high: 290,
        eye: const Vec(0, 2, 21.6),
        target: const Vec(0, -.1, 0),
        floor: _ground - .22,
        groups: [
          MovingGroup(_frame(tones), (_) => _stand),
          MovingGroup(_slide(tones), _sled),
          for (final side in const [1.0, -1.0])
            MovingGroup(_catch(tones), (motion) => _hooks(motion, side)),
        ],
        peg: Peg(
          pose: (motion) => _sled(motion).moved(.1, .2, _half + .22),
          long: 2.1,
          scale: .72,
        ),
        farPeg: Peg(
          pose: (motion) =>
              _sled(motion).moved(.1, .2, -_half - .22) * Pose.turnY(pi),
          long: 2.1,
          scale: .72,
        ),
      );

  static MachineKit _frame(PickerTones tones) {
    final kit = MachineKit(tones);
    for (final side in const [1.0, -1.0]) {
      final z = side * _half;
      kit
        ..beam((-4.2, _ground), (3.9, _ground), z: z)
        ..beam(_at(0, -.24), _at(8.2, -.24), z: z, wide: .4, deep: .34)
        ..rod(_at(.2, .08), _at(8.1, .08), z: z)
        ..beam((3.6, _ground), _at(7.4, -.4), z: z, wide: .36, deep: .36);
      _pinAndStop(kit, side);
    }
    for (final spot in [(-4.2, _ground), (3.9, _ground), _at(8.2, -.15)]) {
      kit.across(spot, -_half, _half);
    }
    kit
      ..board((-4.1, -2), (-1.6, -2.95), .24, 2.7)
      ..beam((-3.9, _ground), (-3.9, -2.2), wide: .4, deep: 1.6);
    kit.upon(() {
      for (var i = 0; i < 6; i++) {
        final x = i * .42;
        final y = i * .16;
        kit.board(
          (-3.95 + x, -1.92 - y),
          (-3.85 + x, -1.96 - y),
          .08,
          2.3,
          stuff: Coat.joint,
        );
      }
    });
    return kit;
  }

  /// The pin that the hook hangs on, and the rubber stop with its holes.
  static void _pinAndStop(MachineKit kit, double side) {
    const at = _locked + _hook - .98;
    final (px, py) = _at(at, -.3);
    kit
      ..pin((px, py), side * 1.3, side * 2.02, .12)
      ..upon(
        () => kit.pin((px, py), side * 2.02, side * 2.1, .2, stuff: Coat.joint),
      )
      ..block(
        px,
        py,
        side * 1.45,
        (1.1, .5, .1),
        stuff: Coat.joint,
        turn: _steep,
      );
    kit.upon(() {
      for (var i = 0; i < 5; i++) {
        kit.pin(
          _at(.2 + i * .32, -.3),
          side * _half + .15,
          side * _half + .19,
          .05,
          stuff: Parts.rubber(kit.tones),
        );
      }
    });
    final (x, y) = _at(_stop - .31, .05);
    kit.block(
      x,
      y,
      side * _half,
      (.24, .62, .5),
      stuff: Parts.rubber(kit.tones),
      turn: _steep,
    );
  }

  static MachineKit _slide(PickerTones tones) {
    final kit = MachineKit(tones);
    for (final side in const [1.0, -1.0]) {
      final z = side * _half;
      kit
        ..beam((-.2, .3), (3.6, .3), z: z, wide: .4, deep: .34)
        ..pin((_hook, .32), side * 1.35, side * 1.62, .13)
        ..upon(() => kit.pin((.1, .2), z + side * .21, z + side * .34, .36))
        ..cushion((3.92, 1), (3.92, 2.2), wide: .62, z: side * .78)
        ..beam((3.9, .4), (3.95, 1.3), z: side * .78, wide: .2, deep: .3);
      _wheels(kit, const [0, 3.4], z);
    }
    return kit
      ..across((0, .35), -_half, _half, wide: .36)
      ..across((3.4, .35), -_half, _half, wide: .36)
      ..cushion((0, .85), (3.3, .85), wide: 1.75, thick: .52);
  }

  /// The hook and its handle, around the pin that both turn on.
  static MachineKit _catch(PickerTones tones) => MachineKit(tones)
    ..sheet(
      const [
        Offset(.2, .16),
        Offset(-.3, .16),
        Offset(-1.26, -.32),
        Offset(-1.26, -.84),
        Offset(-1.08, -.84),
        Offset(-1.05, -.46),
        Offset(-.92, -.46),
        Offset(-.9, -.86),
        Offset(-.76, -.86),
        Offset(-.62, -.55),
        Offset(.16, -.18),
      ],
      0,
      .2,
    )
    ..pin((0, 0), .1, .2, .2, stuff: Coat.joint)
    ..rod((.04, .2), (.21, .98), radius: .085)
    ..rod((.21, .98), (.34, 1.58), radius: .15, stuff: Parts.accent);
}
