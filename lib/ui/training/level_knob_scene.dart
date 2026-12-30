import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../theme/palettes.dart';
import '../solid/light.dart';
import '../solid/mesh.dart';
import '../solid/solid_canvas.dart';
import '../solid/space.dart';
import 'plate_drawings.dart';
import 'solid_plates.dart';

/// A tension knob with a ribbed grip on a round plate, with a mark for each
/// level around it. It turns by 270 degrees from 1 to the highest level.
// policy: allow-public-api drawing of the level knob
class LevelKnobScene extends PickerDrawing {
  LevelKnobScene({
    required this.top,
    required this.at,
    required this.lit,
    required this.numbers,
    this.tones = PickerTones.light,
    super.repaint,
  }) : super(high);

  /// The level at the end of the way.
  final int top;

  /// The level it is turned to, between two while it moves.
  final double Function() at;

  /// Whether there is a level, so that marks are orange.
  final bool Function() lit;
  final SolidNumbers numbers;
  final PickerTones tones;

  static const high = 270.0;

  /// Half of the way it turns.
  static const half = 3 * pi / 4;

  static const _plate = 3.85;
  static const _knob = 1.86;
  static const _marks = 2.68;
  static const _figures = 3.36;

  static final _camera = Camera(
    eye: const Vec(0, 0, 17.6),
    target: const Vec(0, .05, 0),
    focus: 590,
    middle: const Offset(195, 133),
  );
  static final _pose =
      Pose.move(0, .1, 0) * Pose.turnX(-.26) * Pose.turnY(-.14);

  static final _base = Mesh.turned(const [
    (.1, -.4, 0),
    (_plate, -.4, .1),
    (_plate, .1, .16),
    (.1, .1, 0),
  ], sides: 96);
  static final _skirt = Mesh.turned(const [
    (.1, .1, 0),
    (_knob, .1, .05),
    (_knob, .26, .08),
    (.1, .26, 0),
  ], sides: 96);
  static final _grip = Mesh.turned(
    const [(0, .22, 0), (1.74, .22, .14), (1.74, 1.02, .14), (0, 1.02, 0)],
    sides: 140,
    ribs: (14, .1),
  );
  static final _cap = Mesh.turned(const [
    (0, .95, 0),
    (1.22, .95, .06),
    (1.22, 1.12, .09),
    (1.02, 1.08, 0),
    (0, 1.08, 0),
  ], sides: 80);
  static final _pointer = Mesh.block(.28, 1.1, .2, corner: .12);
  static final _ticks = <(bool, bool), Mesh>{};

  static Mesh _tick({required bool long, required bool thin}) =>
      _ticks[(long, thin)] ??= Mesh.block(
        thin ? .07 : .1,
        long ? .4 : .26,
        .1,
        corner: .03,
        edge: .02,
        arc: 3,
        rim: 2,
      );

  static final _face = Stuff(CardioPalette.plate);
  static final _off = Stuff(CardioPalette.mark);

  /// The levels with a number and a longer mark: 1, every fifth one and the
  /// highest. A fifth one too close to the highest has none.
  static Set<int> numbered(int top) => {
    1,
    for (var level = 5; level < top; level += 5)
      if ((top - level) * 2 * half / (top - 1) >= pi / 9) level,
    top,
  };

  /// How far [level] is turned from the top, against the clock.
  double _angle(double level) => half - (level - 1) / (top - 1) * 2 * half;

  Vec _around(double level, double radius, double deep) {
    final angle = _angle(level);
    return Vec(-sin(angle) * radius, cos(angle) * radius, deep);
  }

  /// Where the middle of the knob is seen.
  Offset get centre => _camera.project(_pose.point(const Vec(0, 0, 1)));

  /// The middle of the circle of marks, which a finger goes around.
  Offset get pivot => _camera.project(_pose.point(const Vec(0, 0, .13)));

  /// Where the mark of [level] is seen.
  Offset markAt(int level) =>
      _camera.project(_pose.point(_around(level.toDouble(), _marks, .13)));

  /// Whether [at] lies on the plate.
  bool onPlate(Offset at) =>
      (at - centre).distance <= _plate * _camera.focus / _camera.eye.z + 8;

  /// Whether [at] lies on the knob.
  bool onKnob(Offset at) =>
      (at - centre).distance <= _knob * _camera.focus / _camera.eye.z;

  /// The level whose mark or number is nearest to [at].
  int levelAt(Offset at) {
    var best = 1;
    var near = double.infinity;
    for (var level = 1; level <= top; level++) {
      final away = (markAt(level) - at).distance;
      if (away >= near) continue;
      best = level;
      near = away;
    }
    return best;
  }

  @override
  void draw(Canvas canvas, double end) {
    final solid = SolidCanvas(canvas, _camera);
    canvas.drawPath(
      _camera.disc(_pose.moved(.3, -.45, -.4), _plate),
      _soft(tones.solidShade, 6),
    );
    solid.solid(_base, _pose, _face);
    _scale(solid);
    _knobShadow(solid);
    final turned = _pose * Pose.turnZ(_angle(at()));
    solid
      ..solid(_skirt, turned, _off)
      ..solid(_grip, turned, Parts.rubber(tones))
      ..solid(_cap, turned, Stuff(tones.solidCushion))
      ..solid(_pointer, turned.moved(0, 1, 1.12), Parts.accent);
  }

  static Paint _soft(Color colour, double blur) => Paint()
    ..color = colour
    ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur);

  void _scale(SolidCanvas solid) {
    final long = numbered(top);
    final level = lit() ? at() : 0;
    for (var i = 1; i <= top; i++) {
      final place = _around(i.toDouble(), _marks, .13);
      solid.solid(
        _tick(long: long.contains(i), thin: top > 25),
        _pose.moved(place.x, place.y, place.z) * Pose.turnZ(_angle(i * 1.0)),
        i <= level + .01 ? Parts.accent : _off,
      );
    }
    final face = _pose.moved(0, 0, .13);
    for (final i in long) {
      final place = _around(i.toDouble(), _figures, 0);
      numbers.paint(
        solid,
        face,
        '$i',
        high: .56,
        colour: PlatePalette.solidInk,
        at: Offset(place.x, -place.y),
      );
    }
  }

  /// The shadow of the grip on the plate. It ends before the marks.
  void _knobShadow(SolidCanvas solid) {
    solid.canvas
      ..save()
      ..clipPath(_camera.disc(_pose.moved(0, 0, .1), _plate))
      ..drawPath(
        _camera.disc(_pose.moved(.26, -.38, .1), _knob),
        _soft(tones.solidContact, 4),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(LevelKnobScene old) => true;
}
