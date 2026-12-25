import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../domain/profile.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import 'plates.dart';

/// The width the drawings of the pickers are made for. It reaches 20 beyond
/// both sides of the picker, over the padding of a sheet.
const _width = 390.0;

/// Width and height of a plate from the side, by [plateKind].
const _sides = [
  Size(20, 118),
  Size(17, 118),
  Size(15.5, 105),
  Size(14, 92),
  Size(11, 70),
  Size(9, 54),
  Size(8, 42),
];

/// A drawing made [_width] wide and [height] high, centred, and made smaller
/// where there is less room.
// policy: allow-public-api shared by the drawings of the pickers
abstract class PickerDrawing extends CustomPainter {
  const PickerDrawing(this.height, {super.repaint});
  final double height;

  /// How much smaller it is drawn in [size].
  double scaleIn(Size size) =>
      min(1, min((size.width + 40) / _width, size.height / height));

  Offset _start(Size size, double scale) => Offset(
    (size.width - _width * scale) / 2,
    (size.height - height * scale) / 2,
  );

  /// Where [at] in the widget lies in the drawing.
  Offset inside(Offset at, Size size) {
    final scale = scaleIn(size);
    return (at - _start(size, scale)) / scale;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final scale = scaleIn(size);
    final start = _start(size, scale);
    canvas
      ..save()
      ..translate(start.dx, start.dy)
      ..scale(scale);
    draw(canvas, (size.width + 20 - start.dx) / scale);
    canvas.restore();
  }

  /// [end] is the right edge of the sheet.
  void draw(Canvas canvas, double end);
}

Paint _metalPaint(Rect rect) => Paint()
  ..shader = const LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: PlatePalette.metal,
    stops: PlatePalette.metalStops,
  ).createShader(rect);

void _metal(Canvas canvas, Rect rect, double corner) => canvas.drawRRect(
  RRect.fromRectAndRadius(rect, Radius.circular(corner)),
  _metalPaint(rect),
);

Paint _line(Color color, double width) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeCap = StrokeCap.round;

/// The plates that are on, and the ones that are dropping in.
// policy: allow-public-api shared by the drawings of the pickers
class PlatesShown {
  const PlatesShown({
    required this.load,
    required this.unit,
    required this.colours,
    required this.fresh,
    required this.drop,
  });

  /// From the inside out.
  final List<double> load;
  final WeightUnit unit;
  final PlateColours colours;

  /// Places in [load].
  final Set<int> fresh;
  final Animation<double> drop;

  /// How far a new plate still is from its place.
  double away(int place) => fresh.contains(place)
      ? 30 * (1 - ZMotion.overshoot.transform(drop.value))
      : 0;

  bool differs(PlatesShown old) =>
      old.load.join() != load.join() ||
      old.unit != unit ||
      old.colours != colours;

  /// The plates from the side, the first one ending at [inner], in [room].
  /// With [mirrored] they are the right end of the drawing.
  void paint(
    Canvas canvas, {
    required double inner,
    required double middle,
    required double room,
    bool mirrored = false,
  }) {
    final shapes = [for (final weight in load) _sides[plateKind(weight, unit)]];
    final wide = shapes.fold(-1.5, (sum, shape) => sum + shape.width + 1.5);
    // Many plates move closer together and get thinner.
    final squeeze = wide > room ? room / wide : 1.0;
    var x = inner;
    for (var place = 0; place < load.length; place++) {
      final shape = shapes[place];
      final width = shape.width * squeeze;
      x -= width;
      final left = x - away(place);
      _side(
        canvas,
        Rect.fromLTWH(
          mirrored ? _width - left - width : left,
          middle - shape.height / 2,
          width,
          shape.height,
        ),
        plateLook(colours, load[place], unit),
      );
      x -= 1.5 * squeeze;
    }
  }

  void _side(Canvas canvas, Rect rect, (Color, Color) look) {
    final (fill, ink) = look;
    final shape = RRect.fromRectAndRadius(rect, const Radius.circular(4));
    final shine = Rect.fromLTWH(
      rect.left + rect.width * 0.18,
      rect.top + 4,
      rect.width * 0.18,
      rect.height - 8,
    );
    canvas
      ..drawRRect(shape, Paint()..color = fill)
      ..drawRRect(shape, _line(PlatePalette.sideEdge, 1))
      ..drawRRect(
        RRect.fromRectAndRadius(shine, const Radius.circular(1.5)),
        Paint()
          // A dark number means a light plate, which takes more light.
          ..color = ink.computeLuminance() < 0.2
              ? PlatePalette.sideLightOnLight
              : PlatePalette.sideLight,
      );
  }
}

/// The sled of a machine with plates on both sides.
// policy: allow-public-api drawing of the plate machine picker
class SledDrawing extends PickerDrawing {
  SledDrawing(this.plates) : super(160, repaint: plates.drop);
  final PlatesShown plates;

  @override
  void draw(Canvas canvas, double end) {
    void block(Rect rect, double corner, Color color) => canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(corner)),
      Paint()..color = color,
    );
    block(const Rect.fromLTWH(120, 46, 150, 68), 16, PlatePalette.sled);
    block(const Rect.fromLTWH(134, 58, 122, 44), 10, PlatePalette.sledSeat);
    _metal(canvas, const Rect.fromLTWH(22, 73, 98, 14), 4);
    _metal(canvas, const Rect.fromLTWH(270, 73, 98, 14), 4);
    for (final mirrored in [false, true]) {
      plates.paint(
        canvas,
        inner: 117,
        middle: 80,
        room: 95,
        mirrored: mirrored,
      );
    }
  }

  @override
  bool shouldRepaint(SledDrawing old) => plates.differs(old.plates);
}
