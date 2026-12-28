import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../domain/profile.dart';
import '../../domain/wording.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../solid/light.dart';
import '../solid/mesh.dart';
import '../solid/solid_canvas.dart';
import '../solid/space.dart';
import 'plate_stack.dart';
import 'plates.dart';

/// The radius and the width of a plate, by [plateKind].
const _sizes = [
  (2.25, .42),
  (2.25, .36),
  (2.05, .32),
  (1.8, .28),
  (1.42, .22),
  (1.12, .17),
  (.9, .13),
];

/// The radius of the plate of [weight].
// policy: allow-public-api shared by the drawings of plates
double plateRadius(double weight, WeightUnit unit) =>
    _sizes[plateKind(weight, unit)].$1;

/// The width of the plate of [weight].
// policy: allow-public-api shared by the drawings of plates
double plateWidth(double weight, WeightUnit unit) =>
    _sizes[plateKind(weight, unit)].$2;

/// The parts that several drawings of the pickers are made of.
// policy: allow-public-api shared by the drawings of the pickers
abstract final class Parts {
  static final steel = Stuff(PlatePalette.steel, metal: true);
  static final accent = Stuff(PlatePalette.solidAccent);

  static final _rubber = <PickerTones, Stuff>{};

  /// Rubber, which is lighter on a dark sheet.
  static Stuff rubber(PickerTones tones) =>
      _rubber[tones] ??= Stuff(tones.solidDark);

  /// A rod of radius 1 and length 1, open at the back.
  static final rod = Mesh.turned(const [
    (1, 0, 0),
    (1, 1, 0),
    (0, 1, 0),
  ], sides: 40);

  static final _plates = <int, Mesh>{};

  /// The plate of a [plateKind].
  static Mesh plate(int kind) => _plates[kind] ??= _plate(kind);

  static Mesh _plate(int kind) {
    final (radius, wide) = _sizes[kind];
    final half = wide / 2;
    final deep = min(.07, wide * .22);
    return Mesh.turned([
      (.25, -half, 0),
      (radius, -half, .07),
      (radius, half, .07),
      (radius * .87, half, .035),
      (radius * .83, half - deep, .035),
      (max(radius * .4, .56), half - deep, .035),
      (max(radius * .36, .5), half, .035),
      (.36, half, 0),
    ]);
  }

  /// How far the face of a plate lies behind its rim.
  static double dish(int kind) => min(.07, _sizes[kind].$2 * .22);

  static final _clip = Mesh.turned(const [
    (.2, -.13, 0),
    (.4, -.13, .04),
    (.4, .13, .04),
    (.2, .13, 0),
  ], sides: 40);
  static final _handle = Mesh.block(.22, .62, .2, corner: .07);

  /// How far the middle of the clip is from the plates, and where it ends.
  static const _clipAt = .14;
  static const _clipEnd = .26;

  /// The clip that keeps the plates of [stack] on the bar of [peg]. It gives
  /// where the free part of the bar begins.
  static double paintClip(
    SolidCanvas solid,
    Pose peg,
    PlateStack stack, {
    PickerTones tones = PickerTones.light,
  }) {
    final size = stack.clipped;
    if (size < .02) return stack.end;
    // Turned aside, so that the handle leaves the number of a small plate free.
    final pose =
        peg.moved(0, 0, stack.end + _clipAt * size) *
        Pose.turnZ(.95) *
        Pose.size(max(_bar / .4, size), size);
    solid
      ..solid(_clip, pose, rubber(tones))
      ..solid(_handle, pose.moved(0, .5, 0), accent);
    return stack.end + _clipEnd * size;
  }

  /// The radius of the part of a bar that takes plates.
  static const _bar = .262;

  /// The steel ring around the hole of a plate. It has only the part in front
  /// of the face: nothing would cover what is inside the plate.
  static final hub = Mesh.turned(const [
    (.37, 0, 0),
    (.37, .02, .01),
    (.2, .02, 0),
  ], sides: 40);
}

/// Text on solids. It keeps what it has laid out, as numbers are drawn again
/// in every picture of a movement.
// policy: allow-public-api shared by the drawings of the pickers
class SolidNumbers {
  final _made = <(String, Color, bool), TextPainter>{};
  static const _size = 40.0;

  /// [text] in letters [high] tall in the plane z = 0 of [pose], with its middle
  /// at [at].
  void paint(
    SolidCanvas solid,
    Pose pose,
    String text, {
    required double high,
    required Color colour,
    required Offset at,
    double turn = 0,
    bool strong = true,
    bool fromLeft = false,
  }) {
    final painter = _made[(text, colour, strong)] ??= TextPainter(
      text: TextSpan(
        text: text,
        style: (strong ? ZText.title : ZText.label).copyWith(
          fontSize: _size,
          height: 1,
          color: colour,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final scale = high / _size;
    final half = painter.width / 2;
    final middle = fromLeft ? at + Offset(half * scale, 0) : at;
    solid.flatAround(pose, middle, (canvas) {
      canvas
        ..translate(middle.dx, middle.dy)
        ..rotate(turn)
        ..scale(scale);
      painter.paint(canvas, Offset(-half, -painter.height / 2));
    });
  }

  void dispose() {
    for (final painter in _made.values) {
      painter.dispose();
    }
    _made.clear();
  }
}

/// The plates of a [stack] in their colours.
// policy: allow-public-api shared by the drawings of plates
class SolidPlates {
  const SolidPlates({
    required this.stack,
    required this.unit,
    required this.colours,
    required this.numbers,
    this.lying = false,
    this.tones = PickerTones.light,
  });
  final PlateStack stack;
  final WeightUnit unit;
  final PlateColours colours;
  final SolidNumbers numbers;

  /// Plates that lie on each other are thicker, with the number on the edge.
  final bool lying;

  /// Also for the drawing that the plates belong to.
  final PickerTones tones;

  static const _thicker = 1.55;

  /// The room that the plate of [weight] takes in a stack.
  static double wide(double weight, WeightUnit unit, {bool lying = false}) =>
      plateWidth(weight, unit) * (lying ? _thicker : 1);

  Pose _pose(StackedPlate plate, Pose peg) {
    final size = max(.02, plate.size);
    return peg.moved(0, 0, plate.middle) *
        Pose.size(size, size * stack.thick * (lying ? _thicker : 1));
  }

  /// The plates on [peg], whose axis z points along it to the outside. The
  /// viewer sees their faces.
  void paint(SolidCanvas solid, Pose peg) {
    final all = stack.all.toList();
    for (var i = 0; i < all.length; i++) {
      final plate = all[i];
      final kind = plateKind(plate.weight, unit);
      final pose = _pose(plate, peg);
      final (fill, ink) = plateLook(colours, plate.weight, unit);
      solid.solid(Parts.plate(kind), pose, Stuff(fill));
      if (lying) {
        _onEdge(solid, plate, kind, pose, ink);
      } else {
        _numbers(solid, plate.weight, kind, pose, ink);
      }
      if (i + 1 < all.length) {
        _shade(solid, kind, pose, all[i + 1], peg.out.length);
      }
      // The next plate covers it only once it is large enough.
      if (i + 1 == all.length || all[i + 1].size < 1) {
        solid.solid(
          Parts.hub,
          pose.moved(0, 0, _sizes[kind].$2 / 2),
          Parts.steel,
        );
      }
    }
  }

  /// The plates on a [peg] that points away from the viewer, who sees their
  /// backs.
  void paintBehind(SolidCanvas solid, Pose peg) {
    for (final plate in stack.all.toList().reversed) {
      final kind = plateKind(plate.weight, unit);
      final (fill, _) = plateLook(colours, plate.weight, unit);
      solid.solid(Parts.plate(kind), _pose(plate, peg), Stuff(fill));
    }
  }

  void _numbers(
    SolidCanvas solid,
    double weight,
    int kind,
    Pose pose,
    Color ink,
  ) {
    final radius = _sizes[kind].$1 * .82;
    final (high, at) = kind > 4
        ? (.34, .74)
        : kind == 4
        ? (.36, .76)
        : (.27, .84);
    final front = _sizes[kind].$2 / 2 - Parts.dish(kind) + .006;
    final middle = Offset(0, -radius * (at - high * .04));
    final face = pose.moved(0, 0, front);
    for (final turn in [0.0, pi]) {
      numbers.paint(
        solid,
        face,
        numberText(weight),
        high: high * radius,
        colour: ink,
        at: turn == 0 ? middle : -middle,
        turn: turn,
      );
    }
  }

  /// The number of a lying plate, where its edge is high enough for it.
  void _onEdge(
    SolidCanvas solid,
    StackedPlate plate,
    int kind,
    Pose pose,
    Color ink,
  ) {
    final high = plate.wide * stack.thick * plate.size;
    if (high < .24) return;
    final edge =
        pose.moved(0, -plateRadius(plate.weight, unit) - .012, 0) *
        Pose.turnX(pi / 2);
    // The pose makes the plate thicker, the number must not get taller by it.
    numbers.paint(
      solid,
      edge * Pose.stretched(1, 1 / (stack.thick * _thicker)),
      numberText(plate.weight),
      high: min(.42, high * .8),
      colour: ink,
      at: Offset.zero,
    );
  }

  /// The shadow of the [next] plate on the face of this one. The plates are
  /// drawn [scale] times as large as they are.
  void _shade(
    SolidCanvas solid,
    int kind,
    Pose pose,
    StackedPlate next,
    double scale,
  ) {
    final (radius, wide) = _sizes[kind];
    final face = pose.moved(0, 0, wide / 2);
    final out = face.out.unit;
    final sun = Light.sun;
    final toFace = sun.dot(out);
    if (toFace < .05) return;
    final slide = (sun - out * toFace) * (-.13 * scale / toFace);
    final edge = plateRadius(next.weight, unit) * next.size + .03;
    final from = Pose.move(slide.x, slide.y, slide.z) * face;
    solid.canvas
      ..save()
      ..clipPath(
        // The round edge reaches back beyond the face.
        solid.camera.disc(face, radius)..addPath(
          solid.camera.disc(face.moved(0, 0, -.07), radius),
          Offset.zero,
        ),
      )
      ..drawPath(
        solid.camera.disc(
          from * Pose.size(scale / max(.02, pose.out.length)),
          edge,
        ),
        Paint()
          ..color = tones.solidContact
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
      )
      ..restore();
  }

  /// The shadow of all plates on the floor.
  Path fallen(SolidCanvas solid, Pose peg, double floor) {
    final path = Path();
    for (final plate in stack.all) {
      path.addPath(
        solid.shade(
          peg.moved(0, 0, plate.middle),
          plateRadius(plate.weight, unit) * plate.size,
          floor,
        ),
        Offset.zero,
      );
    }
    return path;
  }

  /// The place in the load of the plate at [at], the nearest one first.
  int? hit(Camera camera, Pose peg, Offset at) {
    for (final plate in stack.all.toList().reversed) {
      final radius = plateRadius(plate.weight, unit);
      final half = plateWidth(plate.weight, unit) / 2;
      final pose = _pose(plate, peg);
      final touched = [
        -half,
        0.0,
        half,
      ].any((end) => camera.disc(pose.moved(0, 0, end), radius).contains(at));
      if (touched) return stack.placeOf(plate);
    }
    return null;
  }
}
