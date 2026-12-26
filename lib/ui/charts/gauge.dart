import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/insights.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';

/// The small gauge in a muscle row. The row says the amount and how it
/// compares, so the gauge is hidden from screen readers.
class UsualGauge extends StatelessWidget {
  const UsualGauge({
    required this.value,
    required this.max,
    this.usual,
    super.key,
  });
  final double value;
  final double max;
  final UsualRange? usual;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: CustomPaint(
        painter: _GaugePainter(
          value: value,
          max: max,
          usual: usual,
          marker: context.z.accent,
          edge: context.z.card,
          tones: context.art.chart,
        ),
        child: const SizedBox(height: 18, width: double.infinity),
      ),
    ),
  );
}

class _GaugePainter extends CustomPainter {
  _GaugePainter({
    required this.value,
    required this.max,
    required this.usual,
    required this.marker,
    required this.edge,
    required this.tones,
  });
  final double value;
  final double max;
  final UsualRange? usual;
  final Color marker;
  final Color edge;
  final ChartTones tones;

  double _share(double amount) => max <= 0 ? 0 : (amount / max).clamp(0, 1);

  void _bar(Canvas canvas, Rect rect, double corner, Color color) =>
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(corner)),
        Paint()..color = color,
      );

  @override
  void paint(Canvas canvas, Size size) {
    final middle = size.height / 2;
    _bar(canvas, Rect.fromLTWH(0, middle - 2, size.width, 4), 2, tones.track);
    final range = usual;
    if (range != null && range.high > 0) {
      final width = size.width * (_share(range.high) - _share(range.low));
      final shown = math.max(size.width * 0.03, width);
      _bar(
        canvas,
        Rect.fromLTWH(size.width * _share(range.low), middle - 6, shown, 12),
        4,
        tones.usual,
      );
    }
    final at = Rect.fromLTWH(size.width * _share(value) - 4, middle - 9, 8, 18);
    _bar(canvas, at.inflate(2), 5, edge);
    _bar(canvas, at, 3, marker);
    final light = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        ChartPalette.markerLight,
        ChartPalette.markerLight.withValues(alpha: 0),
        ChartPalette.markerShade.withValues(alpha: 0),
        ChartPalette.markerShade,
      ],
      stops: const [0, 0.2, 0.7, 1],
    ).createShader(at);
    canvas.drawRRect(
      RRect.fromRectAndRadius(at, const Radius.circular(3)),
      Paint()..shader = light,
    );
  }

  @override
  bool shouldRepaint(_GaugePainter old) =>
      value != old.value ||
      max != old.max ||
      usual?.low != old.usual?.low ||
      usual?.high != old.usual?.high ||
      marker != old.marker ||
      edge != old.edge ||
      tones != old.tones;
}
