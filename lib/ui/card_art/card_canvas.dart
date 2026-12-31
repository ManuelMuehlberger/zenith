import 'dart:math' as math;
import 'dart:ui';

import '../../domain/cover.dart';
import '../../theme/palettes.dart';
import '../ring_path.dart';

/// The width all pictures on a card are drawn for. They grow with the card.
// policy: allow-public-api part of the picture on a card.
const cardArtWidth = 322.0;

/// What the pictures are drawn for below their lower edge: the buttons.
// policy: allow-public-api part of the picture on a card.
const cardArtFoot = 70.0;

/// A canvas [cardArtWidth] wide, with the colours of the card. [canvas] is
/// already scaled to it, [size] is what it covers on the screen.
// policy: allow-public-api part of the picture on a card.
class CardCanvas {
  CardCanvas(
    this.canvas,
    Size size,
    CoverColor color, {
    CardTones tones = CardTones.light,
    this.swipe = 0,
  }) : height = size.height / size.width * cardArtWidth,
       look = tones.looks[color.index],
       tiles = CoverPalette.tiles[color.index];

  final Canvas canvas;

  /// Down to the edge of the card, behind the buttons.
  final double height;
  final CardLook look;
  final List<(Color, Color)> tiles;

  /// How far the card is from the middle, -1 on the right to 1 on the left.
  final double swipe;

  /// Where the buttons start.
  double get foot => height - cardArtFoot;

  /// A shape that is still to come.
  Color tone(double share) => Color.lerp(look.flat, look.ink, share)!;

  Color colorOf(int exercise) => look.art[exercise % look.art.length];

  void fill(Path path, Color color) =>
      canvas.drawPath(path, Paint()..color = color);

  void stroke(Path path, Color color, double width, {bool round = false}) =>
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = round ? StrokeCap.round : StrokeCap.butt
          ..strokeWidth = width
          ..color = color,
      );

  /// Paints strands, where [cut] lets the ground of the card show again.
  void strands(void Function() paint) {
    canvas.saveLayer(
      Rect.fromLTWH(-1, -80, cardArtWidth + 2, height + 81),
      Paint(),
    );
    paint();
    canvas.restore();
  }

  /// Takes a piece out of what [strands] painted so far.
  void cut(Path path, double width) => canvas.drawPath(
    path,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..blendMode = BlendMode.clear,
  );

  /// With a soft edge on what is behind it: faint lines that add up to the
  /// falloff of a blur. A blur itself is too slow for every frame of a swipe.
  void raised(Path path, Color color) {
    const edge = CardArtPalette.edge;
    for (final (width, share) in _falloff) {
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = width
          ..color = edge.withValues(alpha: edge.a * share),
      );
    }
    fill(path, color);
  }

  static const _falloff = [
    (13.0, 0.05),
    (10.0, 0.08),
    (7.6, 0.13),
    (5.2, 0.16),
    (2.8, 0.19),
  ];

  /// A round strand: a dark edge, its colour and the light on it.
  void tube(
    Path path,
    Color color,
    double width, {
    double dark = 0.22,
    double light = 0.4,
  }) {
    stroke(path, Color.lerp(color, CardArtPalette.shade, dark)!, width);
    stroke(
      path.shift(Offset(-width * 0.06, -width * 0.08)),
      color,
      width * 0.72,
    );
    stroke(
      path.shift(Offset(-width * 0.16, -width * 0.18)),
      Color.lerp(color, CardArtPalette.light, light)!,
      width * 0.2,
    );
  }

  /// A strand that runs behind others.
  void tubeBehind(Path path, Color color, double width) {
    final depth = look.ink == CardArtPalette.light
        ? CardArtPalette.shade
        : look.flat;
    tube(path, Color.lerp(color, depth, 0.42)!, width, dark: 0.12, light: 0.1);
  }
}

/// A path along [at] from [from] to [to], as [pieces] smooth curves.
// policy: allow-public-api part of the picture on a card.
Path strandPath(
  Offset Function(double t) at,
  double from,
  double to, {
  int pieces = 6,
}) {
  const near = 0.0001;
  final step = (to - from) / pieces;
  Offset slope(double t) => (at(t + near) - at(t - near)) / (2 * near);
  final path = Path();
  final start = at(from);
  path.moveTo(start.dx, start.dy);
  for (var i = 0; i < pieces; i++) {
    final a = from + i * step;
    final b = a + step;
    final first = at(a) + slope(a) * (step / 3);
    final second = at(b) - slope(b) * (step / 3);
    final end = at(b);
    path.cubicTo(first.dx, first.dy, second.dx, second.dy, end.dx, end.dy);
  }
  return path;
}

/// A petal of [length] and half width [half], from the origin up.
// policy: allow-public-api part of the picture on a card.
Path petalPath(double length, double half) => Path()
  ..cubicTo(-half * 1.25, -length * 0.42, -half * 0.95, -length, 0, -length)
  ..cubicTo(half * 0.95, -length, half * 1.25, -length * 0.42, 0, 0)
  ..close();

/// A piece of a ring around [center] between two angles, 0 is up.
// policy: allow-public-api part of the picture on a card.
Path ringPiece(Offset center, double radius, double from, double to) {
  // A full turn, also one that is short of it only by rounding.
  if (to - from > 2 * math.pi - 0.001) return ringPath(center, radius);
  return Path()..addArc(
    Rect.fromCircle(center: center, radius: radius),
    from - math.pi / 2,
    to - from,
  );
}
