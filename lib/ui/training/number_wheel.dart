import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/weight_step.dart';
import '../../theme/zenith_tokens.dart';
import 'step_motion.dart';

const _extent = 48.0;
const _height = 148.0;

/// The middle of the chosen value.
const _centre = 74.0;

/// One column of the set logger, 48 per value, on dark.
///
/// Drag or flick to change the value, tap the value above or below to move one
/// step of the [grid], tap the chosen one for [onTapValue]. It takes the width it gets.
class NumberWheel extends StatefulWidget {
  const NumberWheel({
    required this.value,
    required this.grid,
    required this.min,
    required this.max,
    required this.format,
    required this.onChanged,
    required this.onTapValue,
    required this.label,
    super.key,
  });
  final double value;

  /// The values it stops at.
  final StepGrid grid;
  final double min;
  final double max;
  final String Function(double) format;
  final ValueChanged<double> onChanged;
  final VoidCallback onTapValue;
  final String label;

  @override
  State<NumberWheel> createState() => _NumberWheelState();
}

class _NumberWheelState extends State<NumberWheel>
    with SingleTickerProviderStateMixin {
  late final StepMotion _motion = StepMotion(
    vsync: this,
    scale: _scale,
    extent: _extent,
    flickLimit: 14,
    ownStop: true,
    onChanged: (value) => widget.onChanged(value),
  );

  StepScale get _scale => (
    value: widget.value,
    grid: widget.grid,
    min: widget.min,
    max: widget.max,
  );

  @override
  void didUpdateWidget(NumberWheel old) {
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

  void _tap(TapUpDetails details) {
    if (_motion.caught) return;
    final y = details.localPosition.dy;
    if (y < 46) {
      _motion.move(-1);
    } else if (y > 102) {
      _motion.move(1);
    } else {
      widget.onTapValue();
    }
  }

  @override
  Widget build(BuildContext context) {
    _motion.calm = ZMotion.calm(context);
    final z = context.z;
    final less = _motion.neighbour(-1);
    final more = _motion.neighbour(1);
    return Semantics(
      container: true,
      label: widget.label,
      value: widget.format(widget.value),
      increasedValue: widget.format(more ?? widget.value),
      decreasedValue: widget.format(less ?? widget.value),
      onIncrease: more == null ? null : () => _motion.move(1),
      onDecrease: less == null ? null : () => _motion.move(-1),
      onTap: widget.onTapValue,
      excludeSemantics: true,
      // The wheel takes a drag after 6 px, before the page starts to scroll.
      child: MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(gestureSettings: const DeviceGestureSettings(touchSlop: 6)),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          dragStartBehavior: DragStartBehavior.down,
          onVerticalDragDown: (_) => _motion.touch(),
          onVerticalDragStart: (_) => _motion.dragStart(),
          onVerticalDragUpdate: (details) =>
              _motion.drag(-details.primaryDelta! / _extent),
          onVerticalDragEnd: (details) =>
              _motion.release(-details.primaryVelocity!),
          onTapUp: _tap,
          child: RepaintBoundary(
            child: CustomPaint(
              size: const Size(double.infinity, _height),
              painter: _WheelPainter(
                motion: _motion,
                format: widget.format,
                text: z.onNight,
                box: z.trainingRaised,
                scaler: MediaQuery.textScalerOf(
                  context,
                ).clamp(maxScaleFactor: 1.3),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WheelPainter extends CustomPainter {
  _WheelPainter({
    required this.motion,
    required this.format,
    required this.text,
    required this.box,
    required this.scaler,
  }) : scale = motion.scale,
       super(repaint: Listenable.merge([motion.position, motion.stop]));

  final StepMotion motion;
  final StepScale scale;
  final String Function(double) format;
  final Color text;
  final Color box;
  final TextScaler scaler;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..clipRect(Offset.zero & size)
      ..drawRRect(
        RRect.fromLTRBR(
          0,
          46,
          size.width,
          102,
          const Radius.circular(ZSize.fieldCorner),
        ),
        Paint()..color = box,
      );
    final position = motion.position.value;
    final middle = motion.snap(position);
    for (var offset = -2; offset <= 2; offset++) {
      final slot = middle + offset;
      if (slot < motion.first - 0.001 || slot > motion.last + 0.001) continue;
      _paintValue(canvas, size.width, slot, (slot - position) * _extent);
    }
  }

  /// One value [y] pixels from the middle, smaller and fainter the further.
  void _paintValue(Canvas canvas, double width, double slot, double y) {
    final far = y.abs() / _extent;
    final opacity = far <= 1 ? 1 - 0.3 * far : max(0.0, 0.7 * (2 - far));
    if (opacity == 0) return;
    final shown = format(motion.valueAt(slot));
    final painter = TextPainter(
      text: TextSpan(
        text: shown,
        style: ZText.number.copyWith(
          fontSize: shown.length > 4 ? 33 : null,
          color: text.withValues(alpha: opacity),
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    final shrink = max(0.5, 1 - 0.45 * far) * min(1.0, width / painter.width);
    canvas
      ..save()
      ..translate(width / 2, _centre + y)
      ..scale(shrink);
    painter
      ..paint(canvas, Offset(-painter.width / 2, -painter.height / 2))
      ..dispose();
    canvas.restore();
  }

  @override
  bool shouldRepaint(_WheelPainter old) =>
      old.scale != scale ||
      old.format != format ||
      old.text != text ||
      old.box != box ||
      old.scaler != scaler;
}
