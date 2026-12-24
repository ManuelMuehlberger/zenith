import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../domain/profile.dart';
import '../../domain/wording.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import 'plates.dart';

/// The width the drawings of the pickers are made for. It reaches 20 beyond
/// both sides of the picker, over the padding of a sheet.
const _width = 390.0;

/// Width and height of a plate from the side, heaviest first.
const _sides = [
  Size(20, 118),
  Size(17, 118),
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

  @override
  void paint(Canvas canvas, Size size) {
    final scale = min(1.0, (size.width + 40) / _width);
    final left = (size.width - _width * scale) / 2;
    canvas
      ..save()
      ..translate(left, (size.height - height * scale) / 2)
      ..scale(scale);
    draw(canvas, (size.width + 20 - left) / scale);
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
    required this.hole,
  });

  /// From the inside out.
  final List<double> load;
  final WeightUnit unit;
  final PlateColours colours;

  /// Places in [load].
  final Set<int> fresh;
  final Animation<double> drop;

  /// The colour behind the drawing, seen through the hole of a disc.
  final Color hole;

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
    final shapes = [
      for (final weight in load)
        _sides[max(0, plateSizes(unit).indexOf(weight))],
    ];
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

/// The left end of the bar.
// policy: allow-public-api drawing of the barbell picker
class BarDrawing extends PickerDrawing {
  BarDrawing(this.plates) : super(150, repaint: plates.drop);
  final PlatesShown plates;

  @override
  void draw(Canvas canvas, double end) {
    _metal(canvas, const Rect.fromLTWH(18, 67, 122, 16), 4);
    _metal(canvas, Rect.fromLTRB(150, 70, max(end, _width), 80), 0);
    plates.paint(canvas, inner: 136, middle: 75, room: 118);
    _metal(canvas, const Rect.fromLTWH(138, 58, 12, 34), 4);
  }

  @override
  bool shouldRepaint(BarDrawing old) => plates.differs(old.plates);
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

/// The belt with the added plates hanging from it, seen from the front.
// policy: allow-public-api drawing of the bodyweight picker
class BeltDrawing extends PickerDrawing {
  BeltDrawing(this.plates) : super(206, repaint: plates.drop);
  final PlatesShown plates;

  @override
  void draw(Canvas canvas, double end) {
    canvas
      ..drawPath(
        Path()
          ..moveTo(92, 22)
          ..cubicTo(120, 52, 270, 52, 298, 22),
        _line(PlatePalette.belt, 22),
      )
      ..drawPath(
        Path()
          ..moveTo(112, 34)
          ..cubicTo(124, 42, 140, 46, 150, 47)
          ..moveTo(240, 47)
          ..cubicTo(250, 46, 266, 42, 278, 34),
        _line(PlatePalette.stitches, 3),
      );
    _chain(canvas);
    _discs(canvas);
    canvas.drawLine(
      const Offset(195, 106),
      const Offset(195, 148),
      _line(PlatePalette.chain, 5),
    );
  }

  void _chain(Canvas canvas) {
    const link = Rect.fromLTRB(-6, -4, 6, 4);
    for (var i = 0; i < 6; i++) {
      for (final side in [1, -1]) {
        canvas
          ..save()
          ..translate(195 - side * (55 - 9.6 * i), 52 + 10.4 * i)
          ..rotate(side * 47 * pi / 180)
          ..drawOval(link, _line(PlatePalette.chain, 2.6))
          ..restore();
      }
    }
  }

  /// One disc for each size that hangs there, the heaviest behind, with how
  /// many there are.
  void _discs(Canvas canvas) {
    final sizes = plates.load.toSet().toList()..sort((a, b) => b.compareTo(a));
    if (sizes.isEmpty) return;
    final step = min(16.0, 40 / sizes.length);
    for (var i = 0; i < sizes.length; i++) {
      final weight = sizes[i];
      final count = plates.load.where((plate) => plate == weight).length;
      final (fill, ink) = plateLook(plates.colours, weight, plates.unit);
      final away = plates.away(plates.load.lastIndexOf(weight));
      final middle = Offset(195, 152 + away);
      final radius = 48 - i * step;
      canvas
        ..drawCircle(middle, radius, Paint()..color = fill)
        ..drawCircle(middle, radius, _line(PlatePalette.sideEdge, 1));
      // The rim of the largest disc.
      if (i == 0) {
        canvas.drawCircle(middle, radius - 9, _line(PlatePalette.faceEdge, 2));
      }
      final inner = i == sizes.length - 1 ? 8 : radius - step;
      _label(
        canvas,
        count == 1 ? numberText(weight) : '$count × ${numberText(weight)}',
        middle + Offset(0, (radius + inner) / 2),
        ZText.tiny.copyWith(
          fontSize: min(12, step + 1),
          fontVariations: ZText.label.fontVariations,
          color: ink,
        ),
      );
    }
    canvas
      ..drawCircle(const Offset(195, 152), 8, Paint()..color = plates.hole)
      ..drawCircle(const Offset(195, 152), 8, _line(PlatePalette.stackHole, 1));
  }

  void _label(Canvas canvas, String text, Offset middle, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    painter
      ..paint(canvas, middle - painter.size.center(Offset.zero))
      ..dispose();
  }

  @override
  bool shouldRepaint(BeltDrawing old) => plates.differs(old.plates);
}
