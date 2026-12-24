import 'package:material_ui/material_ui.dart';

import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/charts/scrub.dart';
import 'exercise_chart_layout.dart';

/// Stairs for the heaviest set over time and a line for the estimate above
/// them. It stands on an orange card.
class ExerciseChart extends StatelessWidget {
  const ExerciseChart({
    required this.points,
    required this.today,
    required this.shown,
    required this.selected,
    required this.onSelected,
    required this.stepText,
    required this.describe,
    required this.semanticLabel,
    super.key,
  });

  /// Oldest first and not empty.
  final List<LiftPoint> points;
  final DateTime today;

  /// The workout the dot stands on, the selected one if there is one.
  final int shown;
  final int? selected;
  final ValueChanged<int?> onSelected;
  final String Function(double step, {required bool long}) stepText;
  final String Function(int) describe;
  final String semanticLabel;

  static const double _height = 184;

  static TextStyle _style(Color color, {required bool bold}) =>
      ZText.tiny.copyWith(
        color: color,
        fontVariations: bold ? const [FontVariation('wght', 750)] : null,
        fontFeatures: const [FontFeature.tabularFigures()],
      );

  static TextPainter _painter(TextSpan span, TextScaler scaler) => TextPainter(
    text: span,
    textDirection: TextDirection.ltr,
    textScaler: scaler,
  )..layout();

  @override
  Widget build(BuildContext context) {
    final colors = context.z;
    final scaler = MediaQuery.textScalerOf(context);
    Size measure(String text, {required bool bold}) {
      final painter = _painter(
        TextSpan(
          text: text,
          style: _style(colors.ink, bold: bold),
        ),
        scaler,
      );
      final size = painter.size;
      painter.dispose();
      return size;
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final layout = LiftLayout(
          points: points,
          today: today,
          size: Size(constraints.maxWidth, _height),
          shown: shown,
          picked: selected != null,
          text: stepText,
          measure: measure,
        );
        return ChartScrub(
          count: points.length,
          selected: selected,
          onSelected: onSelected,
          describe: describe,
          label: semanticLabel,
          focusColor: colors.ink,
          indexAt: (dx, _) => layout.nearest(dx),
          child: RepaintBoundary(
            child: CustomPaint(
              painter: LiftPainter(
                layout: layout,
                scaler: scaler,
                colors: colors,
              ),
              child: SizedBox(
                height: _height + 6 + measure('0', bold: false).height,
                width: double.infinity,
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Draws a [LiftLayout].
@visibleForTesting
class LiftPainter extends CustomPainter {
  LiftPainter({
    required this.layout,
    required this.scaler,
    required this.colors,
  });
  final LiftLayout layout;
  final TextScaler scaler;
  final ZColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final stair = Paint()..color = ChartPalette.stair;
    final stairs = Path();
    for (final step in layout.steps) {
      stairs.addRect(step);
    }
    canvas.drawPath(stairs, stair);
    if (layout.picked) {
      canvas.drawRect(
        layout.chosenStep,
        Paint()..color = ChartPalette.stairChosen,
      );
    }
    if (layout.hasLine) _line(canvas);
    final dot = layout.at(layout.shown);
    if (layout.cursor case final x?) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, layout.size.height),
        Paint()
          ..color = colors.onNight
          ..strokeWidth = 1.5,
      );
    }
    canvas.drawCircle(
      dot,
      LiftLayout.dotRadius,
      Paint()..color = colors.onNight,
    );
    for (final label in layout.labels) {
      _text(canvas, label, colors.onNight);
    }
    for (final month in layout.months) {
      _text(canvas, month, colors.ink);
    }
  }

  void _line(Canvas canvas) {
    void draw(int from, int to, Color color, double width) {
      if (to <= from) return;
      final path = Path()..moveTo(layout.at(from).dx, layout.at(from).dy);
      for (var i = from + 1; i <= to; i++) {
        path.lineTo(layout.at(i).dx, layout.at(i).dy);
      }
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round
          ..color = color,
      );
    }

    draw(0, layout.split, colors.ink, 3);
    draw(layout.split, layout.points.length - 1, colors.onNight, 3.5);
  }

  void _text(Canvas canvas, LiftLabel label, Color color) {
    final painter = ExerciseChart._painter(
      TextSpan(
        text: label.text,
        style: ExerciseChart._style(color, bold: label.bold),
      ),
      scaler,
    );
    painter.paint(canvas, label.rect.topLeft);
    painter.dispose();
  }

  /// The layout is new on every build, and builds only come with changes.
  @override
  bool shouldRepaint(LiftPainter old) => true;
}
