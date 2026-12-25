import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/charts/scrub.dart';
import 'exercise_chart_layout.dart';

/// Stairs for the heaviest set over time and a line for the estimate above
/// them. It stands on an orange card.
class ExerciseChart extends StatefulWidget {
  const ExerciseChart({
    required this.points,
    required this.today,
    required this.shown,
    required this.selected,
    required this.onSelected,
    required this.stepText,
    required this.describe,
    required this.semanticLabel,
    this.condense = false,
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

  /// Draws the best of each period where there is no room for every workout.
  final bool condense;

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
  State<ExerciseChart> createState() => _ExerciseChartState();
}

class _ExerciseChartState extends State<ExerciseChart> {
  LiftLayout? _layout;
  (double, DateTime, TextScaler, bool, String)? _made;
  List<LiftPoint> _points = const [];

  /// The colour does not change the size.
  Size _measure(String text, TextScaler scaler, {required bool bold}) {
    final painter = ExerciseChart._painter(
      TextSpan(
        text: text,
        style: ExerciseChart._style(context.z.ink, bold: bold),
      ),
      scaler,
    );
    final size = painter.size;
    painter.dispose();
    return size;
  }

  /// Worked out again only for other workouts, another width or text size; a
  /// picked day only moves the numbers.
  LiftLayout _lay(double width, TextScaler scaler) {
    // The first number tells the unit and what is measured.
    final made = (
      width,
      widget.today,
      scaler,
      widget.condense,
      widget.stepText(widget.points.first.step, long: true),
    );
    final known = _layout;
    if (known != null && made == _made && listEquals(widget.points, _points)) {
      return _layout = known.choose(
        widget.shown,
        picked: widget.selected != null,
      );
    }
    _made = made;
    _points = widget.points;
    final stepText = widget.stepText;
    return _layout = LiftLayout(
      points: widget.points,
      today: widget.today,
      size: Size(width, ExerciseChart._height),
      shown: widget.shown,
      picked: widget.selected != null,
      text: stepText,
      measure: (text, {required bold}) => _measure(text, scaler, bold: bold),
      condense: widget.condense,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.z;
    final scaler = MediaQuery.textScalerOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final layout = _lay(constraints.maxWidth, scaler);
        return ChartScrub(
          count: widget.points.length,
          selected: widget.selected,
          onSelected: widget.onSelected,
          describe: (index) => switch (layout.breakAfter(index)) {
            final rest? => '${widget.describe(index)}, then $rest',
            null => widget.describe(index),
          },
          label: widget.semanticLabel,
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
                height:
                    ExerciseChart._height +
                    6 +
                    _measure('0', scaler, bold: false).height,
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
    canvas.drawPath(layout.stairs, Paint()..color = ChartPalette.stair);
    if (layout.picked) {
      canvas.drawRect(
        layout.chosenStep,
        Paint()..color = ChartPalette.stairChosen,
      );
    }
    for (final fold in layout.folds) {
      _fold(canvas, fold);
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

  static const _pleats = 4;

  /// How far a pleat goes in at its inner edge.
  static const _pleatDepth = 8.0;
  static const _stripeGap = 6.0;

  /// Stripes that turn at each pleat, every second pleat in the shade.
  void _fold(Canvas canvas, LiftFold fold) {
    final (:rect, :from, :to, after: _, text: _) = fold;
    final wide = rect.width / _pleats;
    final stripe = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = ChartPalette.stair;
    Offset edge(int pleat, {required bool top}) {
      final inner = pleat.isOdd ? _pleatDepth : 0.0;
      final y = top
          ? from + (to - from) * pleat / _pleats + inner
          : rect.bottom - inner;
      return Offset(rect.left + pleat * wide, y);
    }

    for (var pleat = 0; pleat < _pleats; pleat++) {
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
      if (pleat.isOdd) {
        canvas.drawPath(path, Paint()..color = ChartPalette.foldShade);
      }
      final rise = pleat.isOdd ? wide : -wide;
      final start = pleat.isOdd ? -wide : 0.0;
      for (var y = rect.bottom + wide; y > rect.top - wide; y -= _stripeGap) {
        canvas.drawLine(
          Offset(a.dx - 1, y + start - rise / wide),
          Offset(b.dx + 1, y + start + rise + rise / wide),
          stripe,
        );
      }
      canvas.restore();
    }
  }

  void _line(Canvas canvas) {
    void draw(Path path, Color color, double width) => canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..color = color,
    );

    draw(layout.darkLine, colors.ink, 3);
    draw(layout.lightLine, colors.onNight, 3.5);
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

  @override
  bool shouldRepaint(LiftPainter old) =>
      !layout.sameGround(old.layout) ||
      layout.shown != old.layout.shown ||
      layout.picked != old.layout.picked ||
      scaler != old.scaler ||
      colors != old.colors;
}
