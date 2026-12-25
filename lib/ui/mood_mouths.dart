import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

import '../theme/palettes.dart';
import '../theme/zenith_tokens.dart';

/// How long the mouths take to move.
// policy: allow-public-api mood card and page
abstract final class MoodMotion {
  static const arrive = Duration(milliseconds: 1000);
  static const timeframe = Duration(milliseconds: 640);
  static const pick = Duration(milliseconds: 200);
  static const filter = Duration(milliseconds: 250);
}

/// The height of the woven pattern.
const wovenHeight = 180.0;

/// One workout as the mouth of its face.
@immutable
class Mouth {
  const Mouth({
    required this.mood,
    required this.x,
    required this.y,
    required this.width,
    required this.bend,
    required this.stroke,
    this.opacity = 1,
  });

  /// 1 (Bad) to 5 (Great), which decides the colour.
  final int mood;
  final double x;
  final double y;
  final double width;

  /// Above zero it smiles.
  final double bend;
  final double stroke;
  final double opacity;

  Mouth faded(double opacity) => Mouth(
    mood: mood,
    x: x,
    y: y,
    width: width,
    bend: bend,
    stroke: stroke,
    opacity: opacity,
  );

  static Mouth lerp(Mouth a, Mouth b, double t) => Mouth(
    mood: b.mood,
    x: lerpDouble(a.x, b.x, t)!,
    y: lerpDouble(a.y, b.y, t)!,
    width: lerpDouble(a.width, b.width, t)!,
    bend: lerpDouble(a.bend, b.bend, t)!,
    stroke: lerpDouble(a.stroke, b.stroke, t)!,
    opacity: lerpDouble(a.opacity, b.opacity, t)!,
  );
}

void paintMouths(Canvas canvas, Iterable<Mouth> mouths) {
  final paint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  for (final m in mouths) {
    if (m.opacity < 0.01 || m.x < -m.width) continue;
    final end = m.y - m.bend * 0.4;
    canvas.drawPath(
      Path()
        ..moveTo(m.x - m.width / 2, end)
        ..quadraticBezierTo(m.x, m.y + m.bend * 1.4, m.x + m.width / 2, end),
      paint
        ..strokeWidth = m.stroke
        ..color = MoodPalette.mouths[m.mood - 1].withValues(alpha: m.opacity),
    );
  }
}

/// The rated workouts in order of time, woven column by column into a band of
/// [width] and [wovenHeight]. [moods] are oldest first.
List<Mouth> wovenMouths(List<int> moods, double width) {
  final count = moods.length;
  if (count == 0) return const [];
  // The columns whose cells are closest to 1.55 wide for each high.
  var columns = 1;
  var error = double.infinity;
  for (var c = 1; c < 80; c++) {
    final rows = (count / c).ceil();
    final off = math.log(width / c / (wovenHeight / rows) / 1.55).abs();
    if (off < error) {
      error = off;
      columns = c;
    }
  }
  final cell = width / columns;
  return [
    for (var i = 0; i < count; i++) _woven(moods[i], i, count, columns, cell),
  ];
}

Mouth _woven(int mood, int i, int count, int columns, double cell) {
  final column = i * columns ~/ count;
  final first = (column * count / columns).ceil();
  final here = ((column + 1) * count / columns).ceil() - first;
  final row = wovenHeight / here;
  final size = math.min(row, cell / 2);
  return Mouth(
    mood: mood,
    x: (column + 0.5) * cell,
    y: (i - first + 0.5) * row,
    width: cell * 0.76,
    bend: (mood - 3) / 2 * size * 0.95,
    stroke: math.min(20, size * 0.38),
  );
}

/// A single mouth, drawn in a box of 40 by 28 and scaled to [size].
class MouthGlyph extends StatelessWidget {
  const MouthGlyph({
    required this.tilt,
    required this.color,
    required this.size,
    this.span = 30,
    this.stroke = 5,
    super.key,
  });

  /// -1 bent down as far as it goes, 1 up.
  final double tilt;
  final Color color;
  final Size size;
  final double span;
  final double stroke;

  /// The tilt of a mood from 1 to 5.
  static double tiltOf(int mood) => (mood - 3) / 2 * 0.95;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(size: size, painter: _GlyphPainter(this)),
  );
}

class _GlyphPainter extends CustomPainter {
  _GlyphPainter(this.glyph);
  final MouthGlyph glyph;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 40, size.height / 28);
    final bend = glyph.tilt * 13;
    final left = (40 - glyph.span) / 2;
    final end = 14 - bend * 0.4;
    canvas.drawPath(
      Path()
        ..moveTo(left, end)
        ..quadraticBezierTo(20, 14 + bend * 1.4, 40 - left, end),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = glyph.stroke
        ..color = glyph.color,
    );
  }

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.glyph.tilt != glyph.tilt ||
      old.glyph.color != glyph.color ||
      old.glyph.stroke != glyph.stroke;
}

/// A mouth on an orange dot, at the start of a row.
class MouthDot extends StatelessWidget {
  const MouthDot({required this.tilt, required this.color, super.key});
  final double tilt;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 40,
    height: 40,
    alignment: Alignment.center,
    decoration: BoxDecoration(color: context.z.accent, shape: BoxShape.circle),
    child: MouthGlyph(
      tilt: tilt,
      color: color,
      size: const Size(28, 20),
      stroke: 6,
    ),
  );
}
