import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// The most a long break takes across a chart that folds it. A break of one
/// exercise or of the lifting alone fills its whole gap instead.
const foldWidth = 46.0;

/// The least height of a fold between low bars or points, so that its pleats
/// are seen.
const foldLeast = 20.0;

/// A wider fold has more pleats of about this width.
const _pleatWide = foldWidth / 4;

/// How far a pleat goes in at its inner edge.
const _depth = 8.0;
const _stripeGap = 6.0;

/// A long time without an entry, folded like paper: stripes that turn at each
/// pleat, every second pleat in the shade. The upper edge goes from the height
/// [from] on the left to [to] on the right, else along the top of [rect].
void paintFold(
  Canvas canvas,
  Rect rect, {
  required Color stripe,
  required Color shade,
  double? from,
  double? to,
}) {
  final (left, right) = (from ?? rect.top, to ?? rect.top);
  // An even number, so that both edges lie flat.
  final pleats = math.max(4, 2 * (rect.width / (2 * _pleatWide)).round());
  final wide = rect.width / pleats;
  final stroke = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2
    ..color = stripe;
  Offset edge(int pleat, {required bool top}) {
    final inner = pleat.isOdd ? _depth : 0.0;
    final y = top
        ? left + (right - left) * pleat / pleats + inner
        : rect.bottom - inner;
    return Offset(rect.left + pleat * wide, y);
  }

  for (var pleat = 0; pleat < pleats; pleat++) {
    final (a, b) = (edge(pleat, top: true), edge(pleat + 1, top: true));
    final path = Path()
      ..addPolygon([
        a,
        b,
        edge(pleat + 1, top: false),
        edge(pleat, top: false),
      ], true);
    canvas
      ..save()
      ..clipPath(path);
    if (pleat.isOdd) canvas.drawPath(path, Paint()..color = shade);
    final rise = pleat.isOdd ? wide : -wide;
    final start = pleat.isOdd ? -wide : 0.0;
    for (var y = rect.bottom + wide; y > rect.top - wide; y -= _stripeGap) {
      canvas.drawLine(
        Offset(a.dx - 1, y + start - rise / wide),
        Offset(b.dx + 1, y + start + rise + rise / wide),
        stroke,
      );
    }
    canvas.restore();
  }
}
