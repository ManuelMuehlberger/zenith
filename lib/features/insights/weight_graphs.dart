import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';

/// The ruler of the body weight tile over 4 weeks, smaller than `ZRuler`: a
/// line every 0.2, 42 to each whole number, earlier entries as dots.
class SmallRuler extends StatelessWidget {
  const SmallRuler({required this.value, required this.earlier, super.key});

  /// Both in the unit of the profile.
  final double value;
  final List<double> earlier;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size(double.infinity, 50 + scaler.scale(13) * 16 / 13),
          painter: _SmallRulerPainter(
            value: value,
            earlier: earlier,
            colors: context.z,
            scaler: scaler,
          ),
        ),
      ),
    );
  }
}

class _SmallRulerPainter extends CustomPainter {
  _SmallRulerPainter({
    required this.value,
    required this.earlier,
    required this.colors,
    required this.scaler,
  });
  final double value;
  final List<double> earlier;
  final ZColors colors;
  final TextScaler scaler;

  static const _perUnit = 42.0;
  static const _foot = 46.0;
  static const _fade = 0.12;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    final middle = size.width / 2;
    double x(double of) => middle + (of - value) * _perUnit;
    canvas.saveLayer(bounds, Paint());
    final line = Paint()..color = ChartPalette.wheelNeighbour;
    final reach = middle / _perUnit + 1;
    final last = ((value + reach) * 5).floor();
    for (var step = ((value - reach) * 5).ceil(); step <= last; step++) {
      final whole = step % 5 == 0;
      final at = x(step / 5);
      canvas.drawRRect(
        RRect.fromLTRBR(
          at - 1,
          _foot - (whole ? 28 : 14),
          at + 1,
          _foot,
          const Radius.circular(1),
        ),
        line,
      );
      if (whole) _label(canvas, at, step ~/ 5);
    }
    for (final (index, entry) in earlier.indexed) {
      final age = index / max(1, earlier.length - 1);
      canvas.drawCircle(
        Offset(x(entry), 7.5),
        2.5,
        Paint()
          ..color = colors.trainingRaised.withValues(alpha: 0.2 + 0.7 * age),
      );
    }
    // Fades the ends out.
    final clear = colors.ink.withValues(alpha: 0);
    canvas
      ..drawRect(
        bounds,
        Paint()
          ..blendMode = BlendMode.dstIn
          ..shader = ui.Gradient.linear(
            bounds.topLeft,
            bounds.topRight,
            [clear, colors.ink, colors.ink, clear],
            [0, _fade, 1 - _fade, 1],
          ),
      )
      ..restore()
      ..drawRRect(
        RRect.fromLTRBR(
          middle - 2,
          0,
          middle + 2,
          _foot,
          const Radius.circular(2),
        ),
        Paint()..color = colors.accent,
      );
  }

  void _label(Canvas canvas, double x, int number) {
    final label = TextPainter(
      text: TextSpan(
        text: '$number',
        style: ZText.tiny.copyWith(
          color: colors.ink,
          fontVariations: const [FontVariation('wght', 650)],
          height: 16 / 13,
        ),
      ),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    label
      ..paint(canvas, Offset(x - label.width / 2, 50))
      ..dispose();
  }

  @override
  bool shouldRepaint(_SmallRulerPainter old) =>
      value != old.value ||
      !listEquals(earlier, old.earlier) ||
      colors != old.colors ||
      scaler != old.scaler;
}

/// The small line of the body weight tile over 6 months, one step for each
/// entry, from the lowest to the highest.
class WeightLine extends StatelessWidget {
  const WeightLine({required this.values, super.key});
  final List<double> values;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: CustomPaint(
        size: const Size(double.infinity, 62),
        painter: _WeightLinePainter(values, context.z),
      ),
    ),
  );
}

class _WeightLinePainter extends CustomPainter {
  _WeightLinePainter(this.values, this.colors);
  final List<double> values;
  final ZColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final low = values.reduce(min);
    final range = values.reduce(max) - low;
    // Room for the dot at the end.
    final wide = size.width - 6;
    Offset at(int index) => Offset(
      values.length == 1 ? wide : wide * index / (values.length - 1),
      range == 0 ? 32 : 58 - (values[index] - low) / range * 52,
    );
    final path = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < values.length; i++) {
      path.lineTo(at(i).dx, at(i).dy);
    }
    canvas
      ..drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round
          ..color = ChartPalette.bar,
      )
      ..drawCircle(at(values.length - 1), 6, Paint()..color = colors.accent);
  }

  @override
  bool shouldRepaint(_WeightLinePainter old) =>
      !listEquals(values, old.values) || colors != old.colors;
}

/// The line of the body weight tile for "All", over the time of the entries,
/// with the first weight below it. More than [mostDots] entries have no dots
/// but the first and the last one.
class WeightHistoryLine extends StatelessWidget {
  const WeightHistoryLine({
    required this.days,
    required this.values,
    required this.first,
    super.key,
  });

  /// Days since the first entry, one for each value.
  final List<int> days;
  final List<double> values;

  /// The first weight as text.
  final String first;

  static const mostDots = 40;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size(double.infinity, 60 + scaler.scale(13) * 16 / 13),
          painter: WeightHistoryPainter(
            days: days,
            values: values,
            first: first,
            colors: context.z,
            scaler: scaler,
          ),
        ),
      ),
    );
  }
}

/// Public so that tests can ask where things are.
// policy: allow-public-api its tests read the geometry.
class WeightHistoryPainter extends CustomPainter {
  WeightHistoryPainter({
    required this.days,
    required this.values,
    required this.first,
    required this.colors,
    required this.scaler,
  });
  final List<int> days;
  final List<double> values;
  final String first;
  final ZColors colors;
  final TextScaler scaler;

  List<Offset> points(double width) {
    final low = values.reduce(min);
    final range = values.reduce(max) - low;
    final span = days.last - days.first;
    // Room for the dots at both ends.
    final wide = width - 10;
    return [
      for (var i = 0; i < values.length; i++)
        Offset(
          span == 0 ? 4 + wide : 4 + wide * (days[i] - days.first) / span,
          range == 0 ? 27 : 48 - (values[i] - low) / range * 42,
        ),
    ];
  }

  bool get hasDots => values.length <= WeightHistoryLine.mostDots;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final at = points(size.width);
    final path = Path()..moveTo(at.first.dx, at.first.dy);
    for (final point in at.skip(1)) {
      path.lineTo(point.dx, point.dy);
    }
    final dot = Paint()..color = ChartPalette.bar;
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..color = ChartPalette.bar,
    );
    if (hasDots) {
      for (var i = 1; i < at.length - 1; i++) {
        canvas.drawCircle(at[i], 2.6, dot);
      }
    }
    canvas
      ..drawCircle(at.first, 4, dot)
      ..drawCircle(at.last, 6, Paint()..color = colors.accent);
    // One entry is its own number, which stands below already.
    if (values.length < 2) return;
    final label = TextPainter(
      text: TextSpan(
        text: first,
        style: ZText.tiny.copyWith(color: colors.onSteelSoft, height: 16 / 13),
      ),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    // Below the first dot, also where the line starts high.
    label
      ..paint(canvas, Offset(0, at.first.dy + 7))
      ..dispose();
  }

  @override
  bool shouldRepaint(WeightHistoryPainter old) =>
      !listEquals(days, old.days) ||
      !listEquals(values, old.values) ||
      first != old.first ||
      colors != old.colors ||
      scaler != old.scaler;
}
