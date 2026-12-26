import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../solid/mesh.dart';
import '../solid/solid_canvas.dart';
import '../solid/space.dart';
import 'plate_drawings.dart';
import 'solid_plates.dart';

/// How the pin hangs. It swings a little when a plate goes on or off.
// policy: allow-public-api shared by the picker and its drawing
class Swing {
  double angle = 0;
  double _speed = 0;

  void push() => _speed += .03;

  void rest() => angle = _speed = 0;

  /// The next picture. False once it hangs still.
  bool step() {
    _speed = (_speed - angle * .02) * .965;
    angle += _speed;
    if (angle.abs() > .002 || _speed.abs() > .0008) return true;
    rest();
    return false;
  }
}

/// Added weight for the body: plates that lie on the foot of a pin, which hangs
/// from a chain.
// policy: allow-public-api drawing of the bodyweight picker
class PinScene extends PickerDrawing {
  PinScene(this.plates, this.swing, {double height = tallest, super.repaint})
    : super(height);
  final SolidPlates plates;
  final Swing swing;

  static const tallest = 330.0;
  static const room = 3.3;
  static const _long = 4.0;
  static const _top = -3.5;

  /// Less height cuts off the chain, the foot stays.
  late final _camera = Camera(
    eye: const Vec(0, 4.2, 15.6),
    target: const Vec(0, -.15, 0),
    focus: 659.8,
    middle: Offset(195, height - 145),
  );

  Pose get _hang => Pose.move(0, 5.2, 0) * Pose.turnZ(swing.angle);

  Pose get _peg => _hang.moved(0, _top - _long + .1, 0) * Pose.turnX(-pi / 2);

  static final _foot = Mesh.turned(const [
    (.02, -.1, 0),
    (1.3, -.1, .05),
    (1.3, .1, .05),
    (.02, .1, 0),
  ]);
  static final _link = Mesh.ring(.19, .058, high: 1.5);
  static final _eye = Mesh.ring(.34, .08, high: 1.35);
  static final _loop = Mesh.ring(.26, .08);

  @override
  void draw(Canvas canvas, double end) {
    final solid = SolidCanvas(canvas, _camera);
    final hang = _hang;
    final peg = _peg;
    solid.solid(_foot, peg.moved(0, 0, -.1), Parts.rubber(plates.tones));
    plates.paint(solid, peg);
    final from = plates.stack.end;
    solid
      ..solid(
        Parts.rod,
        peg.moved(0, 0, from) * Pose.size(.24, _long - from),
        Parts.steel,
      )
      ..solid(_loop, hang.moved(0, _top + .28, 0) * Pose.turnY(-1), Parts.steel)
      ..solid(
        _eye,
        hang.moved(0, _top + .45, 0) * Pose.turnY(.5),
        Parts.accent,
      );
    for (var i = 0; i < 7; i++) {
      solid.solid(
        _link,
        hang.moved(0, -2.55 + i * .43, 0) *
            Pose.turnY(i.isEven ? pi / 4 : -pi / 4),
        Parts.steel,
      );
    }
  }

  /// The place in the load of the plate that was touched.
  int? plateAt(Offset at) => plates.hit(_camera, _peg, at);

  @override
  bool shouldRepaint(PinScene old) => true;
}
