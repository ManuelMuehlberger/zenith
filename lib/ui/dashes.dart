import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/zenith_tokens.dart';

/// The dashed outline of something not there yet, as large as a card (BT6): 2
/// wide, dashes of 4 with gaps of 2.
// policy: allow-public-api shared by cards of several features
class ZDashes extends CustomPainter {
  const ZDashes(this.color, {this.whole = false});
  final Color color;

  /// 3 wide and without gaps, as something carried would go here.
  final bool whole;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = whole ? 3 : 2
      ..color = color;
    final edge = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(ZSize.cardCorner),
    ).deflate(paint.strokeWidth / 2);
    if (whole) return canvas.drawRRect(edge, paint);
    final outline = Path()..addRRect(edge);
    for (final line in outline.computeMetrics()) {
      for (var at = 0.0; at < line.length; at += 6) {
        canvas.drawPath(
          line.extractPath(at, math.min(at + 4, line.length)),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(ZDashes old) => color != old.color || whole != old.whole;
}
