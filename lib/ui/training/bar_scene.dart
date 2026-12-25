import 'package:material_ui/material_ui.dart';

import '../../theme/palettes.dart';
import '../solid/mesh.dart';
import '../solid/solid_canvas.dart';
import '../solid/space.dart';
import 'plate_drawings.dart';
import 'solid_plates.dart';

/// The left end of a bar with its plates, seen from the front.
// policy: allow-public-api drawing of the barbell picker
class BarScene extends PickerDrawing {
  BarScene(this.plates, {super.repaint}) : super(tallest);
  final SolidPlates plates;

  static const tallest = 270.0;
  static const room = 3.05;
  static const _floor = -2.4;
  static final _camera = Camera(
    eye: const Vec(0, 1.4, 12.6),
    target: const Vec(.25, -.12, 0),
    focus: 584.7,
    middle: const Offset(195, 135),
  );
  static final _bar = Pose.move(.95, .1, 0) * Pose.turnY(-.86);
  static final _peg = _bar.moved(0, 0, .02);

  static final _stop = Mesh.turned(const [
    (.1, -.2, 0),
    (.44, -.2, .06),
    (.44, .1, .06),
    (.36, .2, .035),
    (.1, .2, 0),
  ], sides: 40);
  static final _clip = Mesh.turned(const [
    (.2, -.13, 0),
    (.4, -.13, .04),
    (.4, .13, .04),
    (.2, .13, 0),
  ], sides: 40);
  static final _handle = Mesh.block(.22, .62, .2, corner: .07);

  @override
  void draw(Canvas canvas, double end) {
    final solid = SolidCanvas(canvas, _camera);
    _shadow(solid);
    solid
      ..solid(
        Parts.rod,
        _bar.moved(0, 0, -16) * Pose.size(.15, 16),
        Parts.steel,
      )
      ..solid(_stop, _bar.moved(0, 0, -.2), Parts.steel);
    plates.paint(solid, _peg);
    final from = plates.stack.end;
    final clip = _peg.moved(0, 0, from + .14);
    if (from > 0) {
      solid
        ..solid(_clip, clip, Parts.dark)
        ..solid(_handle, clip.moved(0, .5, 0), Parts.accent);
    }
    final free = from > 0 ? from + .26 : from;
    solid
      ..solid(
        Parts.rod,
        _peg.moved(0, 0, free) * Pose.size(.262, 3.5 - free),
        Parts.steel,
      )
      ..solid(
        Parts.rod,
        _peg.moved(0, 0, 3.48) * Pose.size(.18, .03),
        Parts.dark,
      );
  }

  void _shadow(SolidCanvas solid) {
    final paint = Paint()
      ..color = PlatePalette.solidShade
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7);
    solid.canvas.drawPath(plates.fallen(solid, _peg, _floor), paint);
    solid.canvas.drawLine(
      solid.fallen(_bar.point(const Vec(0, 0, 3.5)), _floor),
      solid.fallen(_bar.point(const Vec(0, 0, -16)), _floor),
      paint..strokeWidth = 11,
    );
  }

  /// The place in the load of the plate that was touched.
  int? plateAt(Offset at) => plates.hit(_camera, _peg, at);

  @override
  bool shouldRepaint(BarScene old) => true;
}
