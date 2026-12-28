import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../domain/wording.dart';
import '../../theme/palettes.dart';
import '../solid/mesh.dart';
import '../solid/solid_canvas.dart';
import '../solid/space.dart';
import 'plate_drawings.dart';
import 'solid_plates.dart';

/// A size on the ruler: the number, its weight in kg, and whether it was added
/// by hand.
typedef DumbbellMark = ({double shown, double kg, bool own});

/// A dumbbell that rolls along the sizes of the gym.
// policy: allow-public-api drawing of the dumbbell picker
class DumbbellScene extends PickerDrawing {
  DumbbellScene({
    required this.marks,
    required this.at,
    required this.numbers,
    this.tones = PickerTones.light,
    this.ink = PlatePalette.solidInk,
    super.repaint,
  }) : super(high);
  final List<DumbbellMark> marks;

  /// The place it is at, between two while it rolls.
  final double Function() at;
  final SolidNumbers numbers;
  final PickerTones tones;

  /// The long lines of the scale, which lie on the sheet.
  final Color ink;

  static const high = 262.0;

  /// The way from one size to the next, in the drawing.
  static const pitch = 74.0;
  static const middle = 195.0;
  static const _pitch = 1.42;
  static const _floor = -1.3;
  static const _large = 1.35;
  static const _hand = 1.35;

  static final _camera = Camera(
    eye: const Vec(0, 4.3, 13.2),
    target: const Vec(0, .1, 0),
    focus: 628,
    middle: const Offset(middle, 118),
  );
  static final _ruler = Pose.move(0, _floor + .01, 2.35) * Pose.turnX(-pi / 2);
  static final _grip = Mesh.turned(const [
    (.13, -_hand / 2, 0),
    (.185, 0, .5),
    (.13, _hand / 2, 0),
  ], sides: 28);
  static final _heads = <double, (Mesh, Mesh)>{};

  static double _radius(double kg) => .3 + .105 * sqrt(kg.clamp(0, 70));
  static double _long(double kg) => .42 + .14 * sqrt(kg.clamp(0, 70));

  /// The head of a dumbbell and the ring around it.
  static (Mesh, Mesh) _head(double kg) => _heads[kg] ??= () {
    final radius = _radius(kg);
    final half = _long(kg) / 2;
    return (
      Mesh.turned([
        (.05, -half, 0),
        (radius, -half, .08),
        (radius, half, .08),
        (radius * .8, half, .035),
        (radius * .76, half - .05, .035),
        (0, half - .05, 0),
      ]),
      Mesh.turned([
        // Only its outside: the head covers the rest.
        (radius + .012, -.05, 0),
        (radius + .012, .05, 0),
      ]),
    );
  }();

  @override
  void draw(Canvas canvas, double end) {
    if (marks.isEmpty) return;
    final solid = SolidCanvas(canvas, _camera);
    final place = at();
    final nearest = place.round().clamp(0, marks.length - 1);
    solid.flat(_ruler, (canvas) => _marks(canvas, place));
    _markNumbers(solid, place);
    final mark = marks[nearest];
    final radius = _radius(mark.kg);
    final pose =
        Pose.move(0, _floor + radius * _large, 0) *
        Pose.turnY(.62) *
        Pose.size(_large) *
        Pose.turnZ((nearest - place) * 1.1);
    _shadow(solid, pose, mark.kg);
    final far = (_hand + _long(mark.kg)) / 2;
    final (head, ring) = _head(mark.kg);
    void side(Pose pose) => solid
      ..solid(head, pose.moved(0, 0, far), Parts.rubber(tones))
      ..solid(ring, pose.moved(0, 0, _hand / 2 + .16), Parts.accent);
    side(pose * Pose.turnY(pi));
    solid.solid(_grip, pose, Parts.steel);
    side(pose);
    final text = numberText(mark.shown);
    numbers.paint(
      solid,
      pose.moved(0, 0, far + _long(mark.kg) / 2 - .044),
      text,
      high: radius * const [0, .76, .66, .52, .44, .36][min(5, text.length)],
      colour: PlatePalette.zenith.first.$2,
      at: Offset.zero,
    );
  }

  void _shadow(SolidCanvas solid, Pose pose, double kg) {
    final path = Path();
    const near = _hand / 2;
    final far = near + _long(kg);
    for (final z in [-far, -(near + far) / 2, -near, near, far]) {
      path.addPath(
        solid.shade(pose.moved(0, 0, z), _radius(kg), _floor),
        Offset.zero,
      );
    }
    solid.canvas.drawPath(
      path,
      Paint()
        ..color = tones.solidShade
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
  }

  /// The marks that are seen at [place].
  (int, int) _around(double place) =>
      (max(0, (place - 5).floor()), min(marks.length - 1, (place + 5).ceil()));

  void _markNumbers(SolidCanvas solid, double place) {
    final (first, last) = _around(place);
    for (var i = first; i <= last; i++) {
      final (:shown, kg: _, :own) = marks[i];
      numbers.paint(
        solid,
        _ruler,
        numberText(shown),
        high: .46,
        colour: own ? tones.solidOwn : tones.solidNumber,
        at: Offset((i - place) * _pitch, 1),
        strong: own,
      );
    }
  }

  void _marks(Canvas canvas, double place) {
    final (first, last) = _around(place);
    void line(double x, double wide, double long, Color colour) =>
        canvas.drawRect(
          Rect.fromLTWH(x - wide / 2, -.21, wide, long),
          Paint()..color = colour,
        );
    for (var i = first; i <= last; i++) {
      final (:shown, kg: _, :own) = marks[i];
      final x = (i - place) * _pitch;
      final round = shown % 10 == 0;
      line(
        x,
        own || round ? .09 : .05,
        own
            ? .6
            : round
            ? .75
            : .42,
        own
            ? PlatePalette.solidAccent
            : round
            ? ink
            : tones.solidTick,
      );
    }
    line(0, .13, .8, PlatePalette.solidAccent);
  }

  @override
  bool shouldRepaint(DumbbellScene old) => true;
}
