import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/zenith_tokens.dart';

/// The dashed outline of something not there yet, as large as a card (BT6): 2
/// wide, dashes of 4 with gaps of 2.
// policy: allow-public-api shared by cards of several features
class ZDashes extends CustomPainter {
  const ZDashes(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = color;
    final outline = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          const Radius.circular(ZSize.cardCorner),
        ).deflate(1),
      );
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
  bool shouldRepaint(ZDashes old) => color != old.color;
}
