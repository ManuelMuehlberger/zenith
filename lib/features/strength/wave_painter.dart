import 'dart:math' as math;
import 'dart:ui' show PointMode;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/strength_waves.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import 'wave_scene.dart';

/// A date below the picture. [align] is 0 for one that starts at [x], 0.5 for
/// one around it and 1 for one that ends there.
typedef WaveDate = ({double x, String text, double align});

/// The weight at the start and today of the exercise that is shown alone.
typedef WaveEnds = ({String first, String last});

/// Draws the picture of a [WaveScene]. The canvas begins
/// [WaveLayout.graphTop] units down the card.
class WavePainter extends CustomPainter {
  const WavePainter({
    required this.scene,
    required this.tones,
    required this.now,
    required this.details,
    required this.dates,
    required this.scaler,
    this.ends,
    this.solo = false,
  });
  final WaveScene scene;
  final WaveTones tones;

  /// How far along the time the picture is shown, 1 is today.
  final double now;

  /// How much of the lines of the gains, the dates and the weights is there,
  /// which fade in after a change.
  final double details;
  final List<WaveDate> dates;
  final WaveEnds? ends;
  final bool solo;
  final TextScaler scaler;

  bool get _past => now <= 0.995;

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / WaveLayout.width;
    canvas.translate(0, -WaveLayout.graphTop);
    _hill(canvas, sx);
    _grid(canvas, sx);
    for (final line in scene.lines.values) {
      _line(canvas, line, sx);
    }
    _crest(canvas, sx);
    _labels(canvas, sx);
    _dates(canvas, sx);
    if (_past) _cursor(canvas, sx);
  }

  void _hill(Canvas canvas, double sx) {
    if (scene.hillAlpha < 0.02) return;
    final path = <double>[...scene.hill];
    final runs = _runs(scene.hillRests);
    final width = WaveLayout.width * sx;
    void draw(List<Color> colors, double from, double to) {
      if (to - from < 0.5) return;
      canvas
        ..save()
        ..clipRect(Rect.fromLTRB(from, 0, to, WaveLayout.bottom));
      for (final (layer, color) in colors.indexed) {
        final share = 1 - layer * 0.2;
        final hill = Path();
        for (final (first, last) in runs) {
          hill.moveTo(
            first == 0 ? -2 : first / waveSteps * width,
            WaveLayout.bottom,
          );
          for (var k = first; k <= last; k++) {
            hill.lineTo(
              k / waveSteps * width + (k == waveSteps ? 2 : 0),
              WaveLayout.bottom - (WaveLayout.bottom - path[k]) * share,
            );
          }
          hill
            ..lineTo(
              last == waveSteps ? width + 2 : last / waveSteps * width,
              WaveLayout.bottom,
            )
            ..close();
        }
        canvas.drawPath(
          hill,
          Paint()..color = color.withValues(alpha: scene.hillAlpha),
        );
      }
      canvas.restore();
    }

    draw(WavePalette.hill, -2, now * width);
    draw(tones.hillPast, now * width, width + 2);
  }

  /// The first and last step of each stretch between the breaks.
  static List<(int, int)> _runs(Set<int> rests) {
    final runs = <(int, int)>[];
    int? first;
    for (var k = 0; k <= waveSteps + 1; k++) {
      if (k <= waveSteps && !rests.contains(k)) {
        first ??= k;
      } else if (first != null) {
        if (k - 1 > first) runs.add((first, k - 1));
        first = null;
      }
    }
    return runs;
  }

  void _grid(Canvas canvas, double sx) {
    if (details <= 0) return;
    for (final (:y, :label) in scene.grid) {
      canvas.drawLine(
        Offset(0, y),
        Offset(WaveLayout.width * sx, y),
        Paint()
          ..strokeWidth = 1
          ..color = (label == null ? WavePalette.startLine : tones.grid)
              .withValues(alpha: details),
      );
    }
  }

  void _labels(Canvas canvas, double sx) {
    if (details <= 0) return;
    for (final (:y, :label) in scene.grid) {
      if (label == null) continue;
      final at = Offset(18 * sx, y - 6);
      _text(canvas, label, at, halo: true, color: WavePalette.label);
    }
    final weights = ends;
    final line = scene.lines.values.where((l) => l.alpha > 0.99).firstOrNull;
    if (weights == null || line == null) return;
    final first = math.min(WaveLayout.soloBottom, line.points.first.dy + 25);
    _text(canvas, weights.first, Offset(18 * sx, first), bold: true);
    if (_past) return;
    _text(
      canvas,
      weights.last,
      Offset(350 * sx, lastBaseline(line)),
      align: 1,
      bold: true,
    );
  }

  /// Where the latest estimate stands: above all of the line that is below it,
  /// as the line can fall at the end.
  static double lastBaseline(WaveLine line) =>
      line.points
          .where((point) => point.dx > 350 - _lastWidth)
          .map((point) => point.dy)
          .fold(line.points.last.dy, math.min) -
      16;

  /// As wide as `228 kg` in the largest text it is drawn in.
  static const _lastWidth = 72;

  void _dates(Canvas canvas, double sx) {
    final y = solo ? WaveLayout.soloDates : WaveLayout.dates;
    for (final (:x, :text, :align) in dates) {
      if (details <= 0) return;
      _text(
        canvas,
        text,
        Offset(x * sx, y),
        align: align,
        color: WavePalette.label,
      );
    }
  }

  /// [at] is where the baseline starts.
  void _text(
    Canvas canvas,
    String text,
    Offset at, {
    Color color = WavePalette.text,
    double align = 0,
    bool bold = false,
    bool halo = false,
  }) {
    final style = (bold ? ZText.smallStrong : ZText.tiny).copyWith(
      fontVariations: [FontVariation('wght', bold ? 750 : 500)],
      height: 1,
    );
    TextPainter layout(Paint? stroke) => TextPainter(
      text: TextSpan(
        text: text,
        style: stroke == null
            ? style.copyWith(color: color.withValues(alpha: details))
            : style.copyWith(foreground: stroke),
      ),
      textDirection: TextDirection.ltr,
      textScaler: scaler.clamp(maxScaleFactor: 1.3),
    )..layout();
    final edge = halo
        ? (Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 5
            ..strokeJoin = StrokeJoin.round
            ..color = tones.ground.withValues(alpha: details))
        : null;
    for (final stroke in [?edge, null]) {
      final painter = layout(stroke);
      final base = painter.computeDistanceToActualBaseline(
        TextBaseline.alphabetic,
      );
      painter
        ..paint(canvas, Offset(at.dx - painter.width * align, at.dy - base))
        ..dispose();
    }
  }

  Offset _at(WaveLine line, int k, double sx) =>
      Offset(line.points[k].dx * sx, line.points[k].dy);

  /// It fades as a whole, so that nothing below it gets darker meanwhile.
  void _crest(Canvas canvas, double sx) {
    final crest = scene.crest;
    if (crest == null || crest.alpha < 0.02) return;
    canvas.saveLayer(
      null,
      Paint()..color = WavePalette.text.withValues(alpha: crest.alpha),
    );
    _line(canvas, crest.fade(1), sx);
    canvas.restore();
  }

  void _line(Canvas canvas, WaveLine line, double sx) {
    if (line.alpha < 0.02) return;
    final alpha = line.alpha.clamp(0.0, 1.0);
    Color on(Color color) => Color.lerp(tones.ground, color, alpha)!;
    bool later(int k) => (k - 0.5) / waveSteps > now;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    if (!line.ranked) {
      // Seen through, or it would be a dark line across the hill.
      _faint(canvas, line, sx, paint, (c) => c.withValues(alpha: alpha));
      return;
    }
    // An edge of the card's colour sets a shown wave off from the others.
    if (line.edge > 0 && !solo) {
      for (var k = 1; k < line.points.length && !later(k); k++) {
        if (!line.joins(k)) continue;
        canvas.drawLine(
          _at(line, k - 1, sx),
          _at(line, k, sx),
          paint
            ..strokeWidth = line.widths[k] + 3
            ..color = tones.ground.withValues(alpha: line.alpha * line.edge),
        );
      }
    }
    final (color, far) = (on(line.color), on(tones.faint));
    for (var k = 0; k < line.points.length; k++) {
      final past = later(k);
      final alone = line.isAlone(k);
      if (alone || line.isDot(k)) {
        final radius = alone ? math.max(3.0, line.widths[k] / 2) : 1.4;
        final at = _at(line, k, sx);
        canvas.drawCircle(
          // Whole also where it is today, at the edge of the card.
          alone
              ? Offset(math.min(at.dx, WaveLayout.width * sx - radius), at.dy)
              : at,
          radius,
          Paint()..color = past ? far : color,
        );
      }
      if (k == 0 || !line.joins(k)) continue;
      canvas.drawLine(
        _at(line, k - 1, sx),
        _at(line, k, sx),
        paint
          ..strokeWidth = past ? math.min(2, line.widths[k]) : line.widths[k]
          ..color = past ? far : color,
      );
    }
  }

  /// One path up to the chosen day and one after it.
  void _faint(
    Canvas canvas,
    WaveLine line,
    double sx,
    Paint paint,
    Color Function(Color) on,
  ) {
    var split = 0;
    while (split < waveSteps && (split + 0.5) / waveSteps <= now) {
      split++;
    }
    void draw(int from, int to, Color color, double width) {
      if (to <= from) return;
      final start = _at(line, from, sx);
      final path = Path()..moveTo(start.dx, start.dy);
      for (var k = from + 1; k <= to; k++) {
        final at = _at(line, k, sx);
        line.joins(k) ? path.lineTo(at.dx, at.dy) : path.moveTo(at.dx, at.dy);
      }
      canvas.drawPath(
        path,
        paint
          ..strokeWidth = width
          ..color = on(color),
      );
      if (line.rests.isEmpty) return;
      // The first step belongs to the part before.
      final dots = [
        for (var k = from == 0 ? 0 : from + 1; k <= to; k++)
          if (line.isDot(k) || line.isAlone(k)) _at(line, k, sx),
      ];
      if (dots.isEmpty) return;
      canvas.drawPoints(
        PointMode.points,
        dots,
        paint..strokeWidth = width + 0.6,
      );
    }

    final width = line.widths.first;
    draw(0, split, line.color, width);
    draw(split, waveSteps, tones.faint, math.min(2, width));
  }

  void _cursor(Canvas canvas, double sx) {
    final x = (solo ? WaveLayout.soloX(now) : now * WaveLayout.width) * sx;
    final to = (solo ? WaveLayout.soloBottom : WaveLayout.bottom) + 6;
    final white = Paint()
      ..color = WavePalette.text
      ..strokeWidth = 1.5;
    canvas.drawLine(Offset(x, WaveLayout.top - 8), Offset(x, to), white);
    final line = solo ? scene.lines.values.firstOrNull : null;
    if (line == null) return;
    final at = now * waveSteps;
    final (i, j) = (at.floor(), math.min(at.floor() + 1, waveSteps));
    final y =
        line.points[i].dy + (line.points[j].dy - line.points[i].dy) * (at - i);
    canvas.drawCircle(Offset(x, y), 7, white);
  }

  @override
  bool shouldRepaint(WavePainter old) =>
      scene != old.scene ||
      tones != old.tones ||
      now != old.now ||
      details != old.details ||
      scaler != old.scaler ||
      solo != old.solo ||
      ends != old.ends ||
      !listEquals(dates, old.dates);
}
