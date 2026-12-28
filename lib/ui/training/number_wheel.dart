import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/exercise.dart';
import '../../domain/wording.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import 'step_motion.dart';

/// Finger movement for one step.
const turnExtent = 48.0;

/// The values that show while it turns, and the distance between them.
const _wheelHeight = 168.0;
const _wheelSlot = 52.0;

/// The style of the number of a field and its wheel.
final numberStyle = ZText.number.copyWith(
  fontFeatures: const [FontFeature.tabularFigures()],
);

/// Turns a value by a vertical drag. It takes the drag after 6 px, before the
/// window does.
// policy: allow-public-api the field and its wheel
class TurnGestures extends StatelessWidget {
  const TurnGestures({
    required this.motion,
    required this.onTurn,
    required this.onLet,
    required this.onCancel,
    required this.child,
    this.onTapUp,
    this.onDown,
    this.behavior = HitTestBehavior.opaque,
    super.key,
  });
  final StepMotion motion;
  final VoidCallback onTurn;

  /// Instead of stopping a flick as the finger comes down.
  final VoidCallback? onDown;
  final HitTestBehavior behavior;

  /// With the velocity in pixels per second, positive upwards in value.
  final ValueChanged<double> onLet;
  final VoidCallback onCancel;
  final GestureTapUpCallback? onTapUp;
  final Widget child;

  @override
  Widget build(BuildContext context) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(gestureSettings: const DeviceGestureSettings(touchSlop: 6)),
    child: GestureDetector(
      behavior: behavior,
      excludeFromSemantics: true,
      dragStartBehavior: DragStartBehavior.down,
      onTapUp: onTapUp,
      onVerticalDragDown: (_) => (onDown ?? motion.touch)(),
      onVerticalDragStart: (_) => onTurn(),
      onVerticalDragUpdate: (details) =>
          motion.drag(-details.primaryDelta! / turnExtent),
      onVerticalDragEnd: (details) => onLet(-details.primaryVelocity!),
      onVerticalDragCancel: onCancel,
      child: child,
    ),
  );
}

/// The value with its neighbours, over its field: a [Positioned] that follows
/// [link]. While the field turns it, [passing] takes the drags over all of it,
/// and taps reach what lies below. With [open] instead it takes drags and taps,
/// and a tap in its middle closes it.
// policy: allow-public-api the wheel of a number field
class NumberWheel extends StatelessWidget {
  const NumberWheel({
    required this.motion,
    required this.link,
    required this.field,
    required this.unit,
    required this.equipment,
    this.open,
    this.passing,
    this.hidden = false,
    super.key,
  });
  final StepMotion motion;
  final LayerLink link;

  /// The size of the field.
  final Size field;
  final String unit;
  final Equipment? equipment;
  final ({
    VoidCallback onTurn,
    ValueChanged<double> onLet,
    VoidCallback onCancel,
    VoidCallback onClose,
  })?
  open;
  final ({
    VoidCallback onDown,
    VoidCallback onTurn,
    ValueChanged<double> onLet,
    VoidCallback onCancel,
  })?
  passing;

  /// Already gone to the eye, and still there for a finger.
  final bool hidden;

  /// A tap goes to the value it hits, and closes on the one in the middle.
  void _tap(TapUpDetails details) {
    if (motion.caught) return;
    final from = details.localPosition.dy - _wheelHeight / 2;
    final steps = (from / _wheelSlot).round().clamp(-1, 1);
    if (steps == 0) return open!.onClose();
    motion.move(steps);
  }

  @override
  Widget build(BuildContext context) {
    final paint = CustomPaint(
      size: Size(field.width, _wheelHeight),
      painter: _WheelPainter(
        motion: motion,
        colors: context.z,
        band: context.art.running.wheelBand,
        unit: unit,
        equipment: equipment,
        base: DefaultTextStyle.of(context).style,
        scaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
      ),
    );
    return Positioned(
      left: 0,
      top: 0,
      width: field.width,
      height: _wheelHeight,
      child: CompositedTransformFollower(
        link: link,
        showWhenUnlinked: false,
        offset: Offset(0, (field.height - _wheelHeight) / 2),
        child: _touched(paint),
      ),
    );
  }

  Widget _touched(Widget paint) {
    if (open case final open?) {
      return TurnGestures(
        motion: motion,
        onTurn: open.onTurn,
        onLet: open.onLet,
        onCancel: open.onCancel,
        onTapUp: _tap,
        child: paint,
      );
    }
    final shown = IgnorePointer(
      child: Opacity(opacity: hidden ? 0 : 1, child: paint),
    );
    if (passing case final passing?) {
      return TurnGestures(
        motion: motion,
        behavior: HitTestBehavior.translucent,
        onDown: passing.onDown,
        onTurn: passing.onTurn,
        onLet: passing.onLet,
        onCancel: passing.onCancel,
        child: shown,
      );
    }
    return shown;
  }
}

class _WheelPainter extends CustomPainter {
  _WheelPainter({
    required this.motion,
    required this.colors,
    required this.band,
    required this.unit,
    required this.equipment,
    required this.base,
    required this.scaler,
  }) : super(repaint: Listenable.merge([motion.position, motion.stop]));

  final StepMotion motion;
  final ZColors colors;

  /// Behind the value in the middle.
  final Color band;
  final String unit;
  final Equipment? equipment;
  final TextStyle base;
  final TextScaler scaler;

  @override
  void paint(Canvas canvas, Size size) {
    const round = Radius.circular(ZSize.trainingCorner);
    final box = RRect.fromRectAndRadius(Offset.zero & size, round);
    canvas
      ..drawShadow(Path()..addRRect(box), colors.shadow, 12, false)
      ..drawRRect(box, Paint()..color = colors.paper)
      ..clipRRect(box)
      ..drawRRect(
        RRect.fromLTRBR(
          6,
          58,
          size.width - 6,
          58 + _wheelSlot,
          const Radius.circular(ZSize.fieldCorner),
        ),
        Paint()..color = band,
      );
    // Where the unit begins, which a long number stops before.
    final unitStyle = ZText.small.copyWith(color: colors.onPaper);
    final room = size.width - 14 - 26 - 4 - _width(unit, unitStyle);
    final position = motion.position.value;
    final middle = motion.snap(position);
    for (var offset = -2; offset <= 2; offset++) {
      final slot = middle + offset;
      if (slot < motion.first - 0.001 || slot > motion.last + 0.001) continue;
      final y = (slot - position) * _wheelSlot;
      final far = (y.abs() / _wheelSlot).clamp(0.0, 1.0);
      final text = loadText(motion.valueAt(slot), equipment);
      final style = numberStyle.copyWith(
        color: colors.onPaper.withValues(alpha: 1 - 0.6 * far),
      );
      _text(
        canvas,
        text,
        style,
        Offset(14, 84 + y),
        scale: min(_sizeAt(far), room / _width(text, style)),
      );
    }
    _text(
      canvas,
      unit,
      unitStyle,
      Offset(size.width - 26, 84),
      endsThere: true,
    );
  }

  /// How large a value [far] from the middle is. In steps too small to see, as
  /// the engine keeps a picture of every letter for each size.
  static double _sizeAt(double far) => ((1 - 0.36 * far) * 50).round() / 50;

  TextPainter _painter(String text, TextStyle style) => TextPainter(
    text: TextSpan(text: text, style: base.merge(style)),
    textDirection: TextDirection.ltr,
    textScaler: scaler,
  )..layout();

  double _width(String text, TextStyle style) {
    final painter = _painter(text, style);
    final width = painter.width;
    painter.dispose();
    return width;
  }

  /// [text] with its middle line at [at], starting or ending there.
  void _text(
    Canvas canvas,
    String text,
    TextStyle style,
    Offset at, {
    double scale = 1,
    bool endsThere = false,
  }) {
    final painter = _painter(text, style);
    canvas
      ..save()
      ..translate(at.dx - (endsThere ? painter.width : 0), at.dy)
      ..scale(scale);
    painter
      ..paint(canvas, Offset(0, -painter.height / 2))
      ..dispose();
    canvas.restore();
  }

  @override
  bool shouldRepaint(_WheelPainter old) =>
      old.motion != motion ||
      old.colors != colors ||
      old.band != band ||
      old.unit != unit ||
      old.equipment != equipment ||
      old.scaler != scaler;
}
