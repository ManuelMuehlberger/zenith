import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/weight_step.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import 'step_motion.dart';

const _extent = 12.0;

/// The measures of the two sizes: in sheets, and on the body weight page.
typedef _Size = ({
  double height,
  double top,
  List<double> lines,
  double mark,
  double labelTop,
  TextStyle label,
  double fade,
  Radius round,
});

const _Size _sheet = (
  height: 96,
  top: 4,
  lines: [22, 36, 52],
  mark: 64,
  labelTop: 66,
  label: ZText.smallStrong,
  fade: 0.14,
  round: Radius.zero,
);

const _Size _page = (
  height: 144,
  top: 28,
  lines: [28, 46, 64],
  mark: 98,
  labelTop: 104,
  label: ZText.label,
  fade: 0.16,
  round: Radius.circular(1),
);

/// A ruler, 12 per step, with a fixed orange mark. Without [onChanged] it is
/// a picture only.
///
/// The number and the buttons beside it belong to the screen.
class ZRuler extends StatefulWidget {
  const ZRuler({
    required this.value,
    required this.grid,
    required this.min,
    required this.max,
    required this.format,
    required this.label,
    this.major,
    this.onChanged,
    this.rolling,
    this.earlier = const [],
    this.large = false,
    super.key,
  });
  final double value;

  /// The values of the lines.
  final StepGrid grid;
  final double min;
  final double max;

  /// Every how many steps a long, labelled line is drawn. Without it, as many
  /// as name a round weight, also where the step of the [grid] changes.
  final int? major;
  final String Function(double) format;
  final String label;
  final ValueChanged<double>? onChanged;

  /// Takes the value under the mark while the ruler rolls, else null. A number
  /// beside the ruler shows it with [RollingNumber]. [onChanged] already gives
  /// the value the ruler stops at.
  final ValueNotifier<double?>? rolling;

  /// Earlier values, drawn as dots above the lines, oldest lightest. Only the
  /// large ruler has room for them.
  final List<double> earlier;

  /// The taller ruler of the body weight page.
  final bool large;

  @override
  State<ZRuler> createState() => _ZRulerState();
}

class _ZRulerState extends State<ZRuler> with SingleTickerProviderStateMixin {
  late final StepMotion _motion = StepMotion(
    vsync: this,
    scale: _scale,
    extent: _extent,
    flickLimit: 60,
    onChanged: (value) => widget.onChanged?.call(value),
    onRolling: (value) {
      if (mounted) widget.rolling?.value = value;
    },
  );

  StepScale get _scale => (
    value: widget.value,
    grid: widget.grid,
    min: widget.min,
    max: widget.max,
  );

  @override
  void didUpdateWidget(ZRuler old) {
    super.didUpdateWidget(old);
    _motion
      ..calm = ZMotion.calm(context)
      ..update(_scale);
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _motion.calm = ZMotion.calm(context);
    final size = widget.large ? _page : _sheet;
    final z = context.z;
    final scaler = MediaQuery.textScalerOf(context);
    final labelHeight = scaler.scale(size.label.fontSize!) * size.label.height!;
    final picture = RepaintBoundary(
      child: CustomPaint(
        size: Size(
          double.infinity,
          max(size.height, size.labelTop + labelHeight),
        ),
        painter: _RulerPainter(
          motion: _motion,
          size: size,
          major: widget.major,
          format: widget.format,
          earlier: widget.earlier,
          ink: z.ink,
          accent: z.accent,
          soft: context.art.chart.wheelNeighbour,
          dot: context.art.chart.bar,
          scaler: scaler,
        ),
      ),
    );
    final change = widget.onChanged != null;
    final less = change ? _motion.neighbour(-1) : null;
    final more = change ? _motion.neighbour(1) : null;
    return Semantics(
      container: true,
      label: widget.label,
      value: widget.format(widget.value),
      increasedValue: more == null ? null : widget.format(more),
      decreasedValue: less == null ? null : widget.format(less),
      onIncrease: more == null ? null : () => _motion.move(1),
      onDecrease: less == null ? null : () => _motion.move(-1),
      excludeSemantics: true,
      child: change ? _gestures(picture) : picture,
    );
  }

  Widget _gestures(Widget child) => LayoutBuilder(
    builder: (context, constraints) => GestureDetector(
      behavior: HitTestBehavior.opaque,
      dragStartBehavior: DragStartBehavior.down,
      onHorizontalDragDown: (_) => _motion.touch(),
      onHorizontalDragStart: (_) => _motion.dragStart(),
      onHorizontalDragUpdate: (details) =>
          _motion.drag(-details.primaryDelta! / _extent),
      onHorizontalDragEnd: (details) =>
          _motion.release(-details.primaryVelocity!),
      onTapUp: (details) {
        if (_motion.caught) return;
        final middle = constraints.maxWidth / 2;
        _motion.move(((details.localPosition.dx - middle) / _extent).round());
      },
      child: child,
    ),
  );
}

/// The number of a ruler. It follows the line under the mark while the ruler
/// rolls, and a screen reader only hears [value], where it stops.
class RollingNumber extends StatelessWidget {
  const RollingNumber({
    required this.value,
    required this.rolling,
    required this.format,
    required this.style,
    this.textScaler,
    super.key,
  });
  final double value;

  /// [ZRuler.rolling] of the ruler it belongs to.
  final ValueListenable<double?> rolling;
  final String Function(double) format;
  final TextStyle style;
  final TextScaler? textScaler;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: rolling,
    builder: (context, passing, _) => Text(
      format(passing ?? value),
      semanticsLabel: passing == null ? null : format(value),
      style: style,
      textScaler: textScaler,
    ),
  );
}

class _RulerPainter extends CustomPainter {
  _RulerPainter({
    required this.motion,
    required this.size,
    required this.major,
    required this.format,
    required this.earlier,
    required this.ink,
    required this.accent,
    required this.soft,
    required this.dot,
    required this.scaler,
  }) : scale = motion.scale,
       super(repaint: motion.position);

  final StepMotion motion;
  final StepScale scale;
  final _Size size;
  final int? major;
  final String Function(double) format;
  final List<double> earlier;
  final Color ink;
  final Color accent;
  final Color soft;
  final Color dot;
  final TextScaler scaler;

  @override
  void paint(Canvas canvas, Size area) {
    final bounds = Offset.zero & area;
    canvas.saveLayer(bounds, Paint());
    _paintScale(canvas, area.width);
    _paintDots(canvas, area.width);
    // Fades the ends out.
    final clear = ink.withValues(alpha: 0);
    canvas
      ..drawRect(
        bounds,
        Paint()
          ..blendMode = BlendMode.dstIn
          ..shader = ui.Gradient.linear(
            bounds.topLeft,
            bounds.topRight,
            [clear, ink, ink, clear],
            [0, size.fade, 1 - size.fade, 1],
          ),
      )
      ..restore()
      ..drawRRect(
        RRect.fromLTRBR(
          area.width / 2 - 2,
          0,
          area.width / 2 + 2,
          size.mark,
          const Radius.circular(2),
        ),
        Paint()..color = accent,
      );
  }

  double _x(double width, double steps) =>
      width / 2 + (steps - motion.position.value) * _extent;

  void _paintScale(Canvas canvas, double width) {
    final reach = width / 2 / _extent + 3;
    final from = max(motion.first, motion.position.value - reach).ceil();
    final to = min(motion.last, motion.position.value + reach).floor();
    final strong = Paint()..color = ink;
    final short = Paint()..color = soft;
    for (var step = from; step <= to; step++) {
      final value = motion.valueAt(step.toDouble());
      // Long lines name round numbers, also where the step changes.
      final every = scale.grid.stepAt(value);
      final span = every * (major ?? rulerMajor(every));
      bool on(double part) =>
          (value / part - (value / part).round()).abs() < 1e-6;
      final long = on(span);
      final height = long ? size.lines[2] : size.lines[on(span / 2) ? 1 : 0];
      final x = _x(width, step.toDouble());
      canvas.drawRRect(
        RRect.fromLTRBR(x - 1, size.top, x + 1, size.top + height, size.round),
        long ? strong : short,
      );
      if (long) _paintLabel(canvas, x, value);
    }
  }

  void _paintLabel(Canvas canvas, double x, double value) {
    final painter = TextPainter(
      text: TextSpan(
        text: format(value),
        style: size.label.copyWith(
          color: ink,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    painter
      ..paint(canvas, Offset(x - painter.width / 2, size.labelTop))
      ..dispose();
  }

  void _paintDots(Canvas canvas, double width) {
    for (var i = 0; i < earlier.length; i++) {
      final age = i / max(1, earlier.length - 1);
      canvas.drawCircle(
        Offset(_x(width, scale.grid.positionOf(earlier[i])), 13),
        5,
        Paint()..color = dot.withValues(alpha: 0.2 + 0.7 * age),
      );
    }
  }

  @override
  bool shouldRepaint(_RulerPainter old) =>
      old.scale != scale ||
      old.size != size ||
      old.major != major ||
      old.format != format ||
      old.earlier != earlier ||
      old.ink != ink ||
      old.accent != accent ||
      old.soft != soft ||
      old.dot != dot ||
      old.scaler != scaler;
}
