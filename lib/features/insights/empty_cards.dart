import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/surfaces.dart';

// Before the first workout: what will stand here, drawn dashed (BT6).

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({
    required this.title,
    required this.drawing,
    required this.text,
    required this.minHeight,
    this.surface = ZSurface.white,
  });
  final String title;
  final Widget drawing;
  final String text;
  final double minHeight;
  final ZSurface surface;

  @override
  Widget build(BuildContext context) => ZCard(
    surface: surface,
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
    child: ConstrainedBox(
      constraints: BoxConstraints(minHeight: minHeight - 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Semantics(header: true, child: Text(title, style: ZText.label)),
          ExcludeSemantics(child: drawing),
          Text(text, style: ZText.small),
        ],
      ),
    ),
  );
}

class EmptyWorkoutsCard extends StatelessWidget {
  const EmptyWorkoutsCard({super.key});

  @override
  Widget build(BuildContext context) => _EmptyCard(
    title: 'Workouts',
    minHeight: 176,
    text: 'Every workout you finish is kept here.',
    drawing: CustomPaint(
      size: const Size(double.infinity, 72),
      painter: _Squares(context.z.dashed),
    ),
  );
}

class EmptyVolumeCard extends StatelessWidget {
  const EmptyVolumeCard({super.key});

  @override
  Widget build(BuildContext context) => const _EmptyCard(
    title: 'Volume',
    surface: ZSurface.peach,
    minHeight: 196,
    text: 'Starts with your first workout.',
    drawing: CustomPaint(
      size: Size(double.infinity, 72),
      painter: _Bars(ChartPalette.emptyOnOrange),
    ),
  );
}

class EmptyStrengthCard extends StatelessWidget {
  const EmptyStrengthCard({super.key});

  @override
  Widget build(BuildContext context) => _EmptyCard(
    title: 'Strength',
    surface: ZSurface.night,
    minHeight: 196,
    text: 'Starts when you repeat an exercise.',
    drawing: CustomPaint(
      size: const Size(double.infinity, 72),
      painter: _Line(context.z.dashed),
    ),
  );
}

/// [path] as dashes of [on] with gaps of [off].
void _dashed(
  Canvas canvas,
  Path path,
  Paint paint, {
  required double on,
  required double off,
}) {
  for (final metric in path.computeMetrics()) {
    for (var at = 0.0; at < metric.length; at += on + off) {
      canvas.drawPath(
        metric.extractPath(at, min(at + on, metric.length)),
        paint,
      );
    }
  }
}

Paint _stroke(Color color, double width) => Paint()
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..color = color;

/// The outline of a box, 2 wide inside its edge.
void _box(Canvas canvas, Rect rect, double corner, Color color) => _dashed(
  canvas,
  Path()..addRRect(
    RRect.fromRectAndRadius(rect, Radius.circular(corner)).deflate(1),
  ),
  _stroke(color, 2),
  on: 4,
  off: 3,
);

class _Squares extends CustomPainter {
  const _Squares(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < 3; i++) {
      _box(canvas, Rect.fromLTWH(i * 80, 0, 72, 72), 18, color);
    }
  }

  @override
  bool shouldRepaint(_Squares old) => color != old.color;
}

class _Bars extends CustomPainter {
  const _Bars(this.color);
  final Color color;

  static const _heights = [30.0, 48.0, 40.0, 64.0];

  @override
  void paint(Canvas canvas, Size size) {
    final width = (size.width - 6 * (_heights.length - 1)) / _heights.length;
    for (final (index, height) in _heights.indexed) {
      _box(
        canvas,
        Rect.fromLTWH(index * (width + 6), size.height - height, width, height),
        6,
        color,
      );
    }
  }

  @override
  bool shouldRepaint(_Bars old) => color != old.color;
}

class _Line extends CustomPainter {
  const _Line(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // Drawn on 140 × 72, in the middle of the card.
    canvas.translate((size.width - 140) / 2, 0);
    _dashed(
      canvas,
      Path()
        ..moveTo(3, 66)
        ..lineTo(36, 52)
        ..lineTo(70, 46)
        ..lineTo(104, 24)
        ..lineTo(137, 8),
      _stroke(color, 2.5)..strokeCap = StrokeCap.round,
      on: 5,
      off: 6,
    );
  }

  @override
  bool shouldRepaint(_Line old) => color != old.color;
}
