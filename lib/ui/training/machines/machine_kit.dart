import 'dart:math';
import 'dart:ui' show Offset;

import '../../../theme/palettes.dart';
import '../../solid/light.dart';
import '../../solid/mesh.dart';
import '../../solid/solid_model.dart';
import '../../solid/space.dart';
import '../solid_plates.dart';
import 'lock_motion.dart';

/// A point of a machine from the side: x along it, y up.
typedef Spot = (double x, double y);

/// Where the plates hang: a peg along the axis z of [pose].
// policy: allow-public-api shared by the models of the machines
class Peg {
  const Peg({
    required this.pose,
    required this.long,
    this.scale = 1,
    this.start = .13,
    this.clip = false,
  });
  final Pose Function(LockMotion motion) pose;
  final double long;

  /// How large the plates are drawn.
  final double scale;

  /// Where the first plate begins.
  final double start;

  /// Whether a clip keeps the plates on.
  final bool clip;

  /// The room for plates, in the size of the plates.
  double get room => (long - start - .12) / scale;
}

/// A machine for plates as solids. Its picture is made for the width of the
/// pickers and is [high] high.
// policy: allow-public-api shared by the models of the machines
class MachineModel {
  const MachineModel({
    required this.high,
    required this.eye,
    required this.target,
    required this.groups,
    required this.peg,
    this.farPeg,
    this.inFront,
    this.floor,
    this.goesOn = false,
  });
  final double high;
  final Vec eye;
  final Vec target;
  final List<MovingGroup> groups;
  final Peg peg;

  /// The peg on the other side. It points away from the viewer.
  final Peg? farPeg;

  /// What stands in front of the plates.
  final MovingGroup? inFront;

  /// How deep the floor is, null where none is seen.
  final double? floor;

  /// Whether the machine is larger than the picture.
  final bool goesOn;
}

/// Solids that move together, and where they stand.
// policy: allow-public-api shared by the models of the machines
class MovingGroup {
  MovingGroup(MachineKit kit, this.pose) : solids = SolidGroup(kit._parts);
  final SolidGroup solids;
  final Pose Function(LockMotion motion) pose;
}

/// The materials of the machines. What a hand turns or pulls has the accent.
// policy: allow-public-api shared by the models of the machines
abstract final class Coat {
  static final frame = Stuff(PlatePalette.solidFrame);
  static final board = Stuff(PlatePalette.solidBoard);
  static final joint = Stuff(PlatePalette.solidJoint);
}

/// Puts the parts of one group together. A machine lies in the plane x-y, z is
/// its width.
// policy: allow-public-api shared by the models of the machines
class MachineKit {
  MachineKit(this.tones);

  /// The appearance the machine is built for.
  final PickerTones tones;
  late final _cushion = Stuff(tones.solidCushion, shine: .3);
  final _parts = <SolidPart>[];
  var _base = Pose.none;
  var _nearer = 0.0;

  /// Longer sides of triangles are cut.
  static const _longest = 1.1;

  /// Everything that [build] adds stands in [pose].
  void within(Pose pose, void Function() build) {
    final before = _base;
    _base = before * pose;
    build();
    _base = before;
  }

  /// What [build] adds lies on the parts before it, or goes around them.
  void upon(void Function() build) {
    _nearer = .3;
    build();
    _nearer = 0;
  }

  void add(Mesh mesh, Pose pose, Stuff stuff) =>
      _put(mesh.fine(_longest), pose, stuff);

  void _put(Mesh fine, Pose pose, Stuff stuff) =>
      _parts.add(SolidPart(fine, _base * pose, stuff, nearer: _nearer));

  /// Many parts of the machines are the same: left and right, and the frames.
  static final _made = <Object, Mesh>{};

  static Mesh _once(Object size, Mesh Function() make) =>
      _made[size] ??= make().fine(_longest);

  static Pose _between(Spot a, Spot b, double z) =>
      Pose.move((a.$1 + b.$1) / 2, (a.$2 + b.$2) / 2, z) *
      Pose.turnZ(atan2(b.$2 - a.$2, b.$1 - a.$1));

  static double _far(Spot a, Spot b) =>
      sqrt(pow(b.$1 - a.$1, 2) + pow(b.$2 - a.$2, 2));

  static Mesh _block(double wide, double high, double deep) => _once(
    ('block', wide, high, deep),
    () => Mesh.block(
      wide,
      high,
      deep,
      corner: min(.12, min(wide, high) * .3),
      edge: .03,
      arc: 3,
      rim: 2,
    ),
  );

  /// A block with its middle at [x], [y], [z].
  void block(
    double x,
    double y,
    double z,
    (double, double, double) size, {
    Stuff? stuff,
    double turn = 0,
  }) => _put(
    _block(size.$1, size.$2, size.$3),
    Pose.move(x, y, z) * Pose.turnZ(turn),
    stuff ?? Coat.frame,
  );

  /// A square tube from [a] to [b].
  void beam(
    Spot a,
    Spot b, {
    double z = 0,
    double wide = .42,
    double deep = .42,
    Stuff? stuff,
  }) => _put(
    _block(_far(a, b) + wide, wide, deep),
    _between(a, b, z),
    stuff ?? Coat.frame,
  );

  /// A flat board from [a] to [b] that is [high] thick.
  void board(Spot a, Spot b, double high, double deep, {Stuff? stuff}) => _put(
    _block(_far(a, b), high, deep),
    _between(a, b, 0),
    stuff ?? Coat.board,
  );

  /// A square tube along the width.
  void across(Spot at, double from, double to, {double wide = .42}) =>
      block(at.$1, at.$2, (from + to) / 2, (wide, wide, (to - from).abs()));

  static Mesh _round(double radius, double long) => _once(
    ('round', radius, long),
    () => Mesh.turned([
      (0, 0, 0),
      (radius, 0, 0),
      (radius, long, 0),
      (0, long, 0),
    ], sides: radius < .2 ? 14 : 28),
  );

  /// A round rod from [a] to [b].
  void rod(Spot a, Spot b, {double z = 0, double radius = .13, Stuff? stuff}) =>
      _put(
        _round(radius, _far(a, b)),
        Pose.move(a.$1, a.$2, z) *
            Pose.turnZ(atan2(b.$2 - a.$2, b.$1 - a.$1)) *
            Pose.turnY(pi / 2),
        stuff ?? Parts.steel,
      );

  /// A round pin along the width.
  void pin(Spot at, double from, double to, double radius, {Stuff? stuff}) =>
      _put(
        _round(radius, (to - from).abs()),
        Pose.move(at.$1, at.$2, min(from, to)),
        stuff ?? Parts.steel,
      );

  /// A cushion from [a] to [b].
  void cushion(
    Spot a,
    Spot b, {
    required double wide,
    double thick = .5,
    double z = 0,
  }) => add(
    Mesh.block(
      _far(a, b),
      wide,
      thick,
      corner: min(.32 + thick * .42, min(wide, _far(a, b)) / 2 - .01),
      edge: thick * .42,
      rim: 5,
    ),
    _between(a, b, z) * Pose.turnX(-pi / 2),
    _cushion,
  );

  /// A part cut from a sheet, with its middle at [z].
  void sheet(List<Offset> outline, double z, double deep, {Stuff? stuff}) =>
      add(Mesh.sheet(outline, deep), Pose.move(0, 0, z), stuff ?? Parts.accent);
}
