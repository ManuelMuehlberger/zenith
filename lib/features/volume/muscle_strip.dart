import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/palettes.dart';

/// One small field for each block of the chart, further from the card the more
/// sets.
class MuscleStrip extends StatelessWidget {
  const MuscleStrip({
    required this.values,
    required this.max,
    this.picked,
    this.unit = 'week',
    super.key,
  });

  /// Sets a week, oldest first.
  final List<double> values;

  /// The strongest grey is near this, the same in every row.
  final double max;

  /// The block picked in the chart. The others step back.
  final int? picked;

  /// The one of [heat] for nothing, a little, much and the most.
  static Color shade(List<Color> heat, double value, double max) {
    if (value <= 0) return heat[0];
    final share = value / max;
    return heat[share < 0.35 ? 1 : (share < 0.8 ? 2 : 3)];
  }

  /// What one field stands for: a week, or a period of "All".
  final String unit;

  /// How many of the blocks had any set, said for the strip.
  String get spoken =>
      'trained in ${values.where((value) => value > 0).length} of '
      '${values.length} ${unit}s';

  /// As high as the gauge it stands in for.
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: CustomPaint(
        painter: _StripPainter(
          values: values,
          max: max,
          picked: picked,
          heat: context.art.chart.heat,
        ),
        child: const SizedBox(height: 18, width: double.infinity),
      ),
    ),
  );
}

class _StripPainter extends CustomPainter {
  const _StripPainter({
    required this.values,
    required this.max,
    required this.picked,
    required this.heat,
  });
  final List<double> values;
  final double max;
  final int? picked;
  final List<Color> heat;

  static const double _field = 13;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    // Many blocks in a narrow row get closer together.
    final gap = min(1.0, size.width / values.length / 4);
    final width = (size.width - gap * (values.length - 1)) / values.length;
    final radius = Radius.circular(min(2, width / 3));
    for (final (index, value) in values.indexed) {
      final color = MuscleStrip.shade(heat, value, max);
      final faded = picked != null && picked != index;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            index * (width + gap),
            (size.height - _field) / 2,
            width,
            _field,
          ),
          radius,
        ),
        Paint()..color = faded ? color.withValues(alpha: 0.35) : color,
      );
    }
  }

  @override
  bool shouldRepaint(_StripPainter old) =>
      !listEquals(old.values, values) ||
      old.max != max ||
      old.picked != picked ||
      old.heat != heat;
}
