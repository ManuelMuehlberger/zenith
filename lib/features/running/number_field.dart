import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/exercise.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/press.dart';
import '../../ui/training.dart';
import '../../ui/training/step_motion.dart';

/// Finger movement for one step.
const _extent = 48.0;

/// The values that show while it turns, and the distance between them.
const _wheelHeight = 168.0;
const _wheelSlot = 52.0;

/// A number to enter: a large white field. Dragging up or down turns it, a tap
/// opens its sheet with [onOpen].
class NumberField extends StatefulWidget {
  const NumberField({
    required this.value,
    required this.grid,
    required this.min,
    required this.max,
    required this.unit,
    required this.label,
    required this.height,
    required this.onChanged,
    required this.onOpen,
    this.equipment,
    this.open = false,
    super.key,
  });
  final double value;

  /// The values it stops at.
  final StepGrid grid;
  final double min;
  final double max;
  final String unit;

  /// Of a weight field, for how the weight is written.
  final Equipment? equipment;

  /// What a screen reader calls it.
  final String label;
  final double height;
  final ValueChanged<double> onChanged;
  final VoidCallback onOpen;

  /// Its sheet is open, which puts an orange ring around it.
  final bool open;

  @override
  State<NumberField> createState() => _NumberFieldState();
}

class _NumberFieldState extends State<NumberField>
    with SingleTickerProviderStateMixin {
  late final StepMotion _motion = StepMotion(
    vsync: this,
    scale: _scale,
    extent: _extent,
    flickLimit: 14,
    ownStop: true,
    onChanged: (value) => widget.onChanged(value),
  );
  final _wheel = OverlayPortalController();
  final _link = LayerLink();
  Timer? _away;
  var _held = false;
  var _focused = false;

  StepScale get _scale => (
    value: widget.value,
    grid: widget.grid,
    min: widget.min,
    max: widget.max,
  );

  @override
  void initState() {
    super.initState();
    _motion.position.addStatusListener(_stood);
  }

  @override
  void didUpdateWidget(NumberField old) {
    super.didUpdateWidget(old);
    _motion
      ..calm = ZMotion.calm(context)
      ..update(_scale);
  }

  @override
  void dispose() {
    _away?.cancel();
    _motion.dispose();
    super.dispose();
  }

  void _turn() {
    _away?.cancel();
    _held = true;
    _wheel.show();
    _motion.dragStart();
  }

  void _let(double velocity) {
    _held = false;
    _motion.release(velocity);
    if (!_motion.position.isAnimating) _putAway();
  }

  void _stood(AnimationStatus status) {
    if (status == AnimationStatus.completed && !_held) _putAway();
  }

  void _putAway() {
    if (!_wheel.isShowing) return;
    _away?.cancel();
    _away = Timer(ZMotion.drop, () {
      if (mounted) _wheel.hide();
    });
  }

  void _open() {
    unawaited(HapticFeedback.lightImpact());
    widget.onOpen();
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final steps = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowUp => 1,
      LogicalKeyboardKey.arrowDown => -1,
      _ => 0,
    };
    if (steps == 0) return KeyEventResult.ignored;
    _motion.move(steps);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    _motion.calm = ZMotion.calm(context);
    final less = _motion.neighbour(-1);
    final more = _motion.neighbour(1);
    String written(double value) => loadText(value, widget.equipment);
    final text = written(widget.value);
    return Semantics(
      container: true,
      button: true,
      label: widget.label,
      value: '$text ${widget.unit}',
      increasedValue: '${written(more ?? widget.value)} ${widget.unit}',
      decreasedValue: '${written(less ?? widget.value)} ${widget.unit}',
      onIncrease: more == null ? null : () => _motion.move(1),
      onDecrease: less == null ? null : () => _motion.move(-1),
      onTap: _open,
      excludeSemantics: true,
      child: Focus(
        onKeyEvent: _key,
        canRequestFocus: false,
        skipTraversal: true,
        child: OverlayPortal(
          controller: _wheel,
          overlayChildBuilder: _turning,
          child: CompositedTransformTarget(
            link: _link,
            child: _gestures(context, _field(context, text)),
          ),
        ),
      ),
    );
  }

  /// It takes a drag after 6 px, before the window does.
  Widget _gestures(BuildContext context, Widget child) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(gestureSettings: const DeviceGestureSettings(touchSlop: 6)),
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      dragStartBehavior: DragStartBehavior.down,
      onVerticalDragDown: (_) => _motion.touch(),
      onVerticalDragStart: (_) => _turn(),
      onVerticalDragUpdate: (details) =>
          _motion.drag(-details.primaryDelta! / _extent),
      onVerticalDragEnd: (details) => _let(-details.primaryVelocity!),
      onVerticalDragCancel: () {
        if (_held) _let(0);
      },
      child: child,
    ),
  );

  Widget _field(BuildContext context, String text) => ZPress.custom(
    onTap: () {
      if (!_motion.caught) _open();
    },
    builder: (focused) {
      _focused = focused;
      final z = context.z;
      return Container(
        height: widget.height,
        padding: const EdgeInsets.only(left: 14, right: 12),
        decoration: BoxDecoration(
          color: z.card,
          borderRadius: const BorderRadius.all(
            Radius.circular(ZSize.trainingCorner),
          ),
          border: widget.open || _focused
              ? Border.all(
                  color: z.accent,
                  width: 3,
                  strokeAlign: BorderSide.strokeAlignOutside,
                )
              : null,
        ),
        child: Row(
          children: [
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  text,
                  textScaler: MediaQuery.textScalerOf(
                    context,
                  ).clamp(maxScaleFactor: 1.3),
                  style: _number.copyWith(color: z.ink),
                ),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              widget.unit,
              textScaler: MediaQuery.textScalerOf(
                context,
              ).clamp(maxScaleFactor: 1.3),
              style: ZText.small.copyWith(color: z.inkSoft),
            ),
            const SizedBox(width: 8),
            CustomPaint(size: const Size(14, 24), painter: _Arrows(z.dashed)),
          ],
        ),
      );
    },
  );

  /// The value with its neighbours, above everything while it turns.
  Widget _turning(BuildContext context) {
    final box = this.context.findRenderObject()! as RenderBox;
    return Positioned(
      left: 0,
      top: 0,
      width: box.size.width,
      height: _wheelHeight,
      child: CompositedTransformFollower(
        link: _link,
        showWhenUnlinked: false,
        offset: Offset(0, (widget.height - _wheelHeight) / 2),
        child: IgnorePointer(
          child: CustomPaint(
            painter: _WheelPainter(
              motion: _motion,
              colors: context.z,
              unit: widget.unit,
              equipment: widget.equipment,
              base: DefaultTextStyle.of(context).style,
              scaler: MediaQuery.textScalerOf(
                context,
              ).clamp(maxScaleFactor: 1.3),
            ),
          ),
        ),
      ),
    );
  }
}

final _number = ZText.number.copyWith(
  fontFeatures: const [FontFeature.tabularFigures()],
);

/// The two small arrows that say the field turns.
class _Arrows extends CustomPainter {
  const _Arrows(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    Path()
      ..moveTo(3, 9)
      ..lineTo(7, 5)
      ..lineTo(11, 9)
      ..moveTo(3, 15)
      ..lineTo(7, 19)
      ..lineTo(11, 15),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color,
  );

  @override
  bool shouldRepaint(_Arrows old) => color != old.color;
}

class _WheelPainter extends CustomPainter {
  _WheelPainter({
    required this.motion,
    required this.colors,
    required this.unit,
    required this.equipment,
    required this.base,
    required this.scaler,
  }) : super(repaint: Listenable.merge([motion.position, motion.stop]));

  final StepMotion motion;
  final ZColors colors;
  final String unit;
  final Equipment? equipment;
  final TextStyle base;
  final TextScaler scaler;

  @override
  void paint(Canvas canvas, Size size) {
    const round = Radius.circular(ZSize.trainingCorner);
    final box = RRect.fromRectAndRadius(Offset.zero & size, round);
    canvas
      ..drawShadow(Path()..addRRect(box), colors.ink, 12, false)
      ..drawRRect(box, Paint()..color = colors.card)
      ..clipRRect(box)
      ..drawRRect(
        RRect.fromLTRBR(
          6,
          58,
          size.width - 6,
          58 + _wheelSlot,
          const Radius.circular(ZSize.fieldCorner),
        ),
        Paint()..color = colors.page,
      );
    final position = motion.position.value;
    final middle = motion.snap(position);
    for (var offset = -2; offset <= 2; offset++) {
      final slot = middle + offset;
      if (slot < motion.first - 0.001 || slot > motion.last + 0.001) continue;
      final y = (slot - position) * _wheelSlot;
      final far = (y.abs() / _wheelSlot).clamp(0.0, 1.0);
      _text(
        canvas,
        loadText(motion.valueAt(slot), equipment),
        _number.copyWith(color: colors.ink.withValues(alpha: 1 - 0.6 * far)),
        Offset(14, 84 + y),
        scale: 1 - 0.36 * far,
      );
    }
    _text(
      canvas,
      unit,
      ZText.small.copyWith(color: colors.ink),
      Offset(size.width - 26, 84),
      endsThere: true,
    );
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
    final painter = TextPainter(
      text: TextSpan(text: text, style: base.merge(style)),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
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
      old.unit != unit ||
      old.equipment != equipment ||
      old.scaler != scaler;
}
