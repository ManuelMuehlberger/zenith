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
import 'close_layer.dart';
import 'number_wheel.dart';

/// The right end of a field, where a tap on the arrows opens the wheel.
const _arrowsRoom = 48.0;

/// Left of the number, and between it and the unit.
const _left = 12.0;
const _gap = 4.0;

/// A number to enter: a large white field. Dragging up or down turns it, a tap
/// opens its sheet with [onOpen], and a tap on its arrows opens the wheel.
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
    extent: turnExtent,
    flickLimit: 14,
    ownStop: true,
    onChanged: (value) => widget.onChanged(value),
  );
  final _wheel = OverlayPortalController();
  final _link = LayerLink();
  Timer? _away;
  Timer? _press;
  var _held = false;
  var _focused = false;

  /// The wheel was opened by the arrows and stays.
  var _pinned = false;

  /// The finger lay there too long for a tap.
  var _long = false;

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
    _press?.cancel();
    _motion.dispose();
    super.dispose();
  }

  void _turn() {
    _away?.cancel();
    _held = true;
    if (!_pinned) _wheel.show();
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

  void _cancel() {
    if (_held) _let(0);
  }

  void _open() {
    unawaited(HapticFeedback.lightImpact());
    widget.onOpen();
  }

  /// Opens the wheel and leaves it open.
  void _pin() {
    unawaited(HapticFeedback.lightImpact());
    _away?.cancel();
    _wheel.hide();
    _motion.touch();
    setState(() => _pinned = true);
  }

  void _unpin() {
    _held = false;
    setState(() => _pinned = false);
  }

  /// A long hold is no tap, and neither is a touch that stops a flick.
  void _tapped(VoidCallback then) {
    final long = _long;
    _long = false;
    if (!long && !_motion.caught) then();
  }

  void _down(PointerDownEvent event) {
    _press?.cancel();
    _long = false;
    _press = Timer(kLongPressTimeout, () => _long = true);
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
    return PopScope(
      canPop: !_pinned,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _pinned) _unpin();
      },
      child: Focus(
        onKeyEvent: _key,
        canRequestFocus: false,
        skipTraversal: true,
        child: OverlayPortal(
          controller: _wheel,
          overlayChildBuilder: _turning,
          child: Semantics(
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
            child: CloseLayerPortal(
              open: _pinned,
              onClose: _unpin,
              builder: _staying,
              child: CompositedTransformTarget(
                link: _link,
                child: _touch(context, text),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _touch(BuildContext context, String text) => Listener(
    onPointerDown: _down,
    onPointerUp: (_) => _press?.cancel(),
    child: TurnGestures(
      motion: _motion,
      onTurn: _turn,
      onLet: _let,
      onCancel: _cancel,
      child: Stack(
        children: [
          _field(context, text),
          Positioned(
            top: 0,
            right: 0,
            bottom: 0,
            width: _arrowsRoom,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTap: () => _tapped(_pin),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _field(BuildContext context, String text) => ZPress.custom(
    onTap: () => _tapped(_open),
    builder: (focused) {
      _focused = focused;
      final z = context.z;
      return Container(
        height: widget.height,
        padding: const EdgeInsets.only(left: _left),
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
            Expanded(child: _reading(context, text)),
            SizedBox(
              width: _arrowsRoom,
              child: Center(
                child: CustomPaint(
                  size: const Size(14, 24),
                  painter: _Arrows(z.dashed),
                ),
              ),
            ),
          ],
        ),
      );
    },
  );

  /// The number with its unit beside it, or below it in a narrow field.
  Widget _reading(BuildContext context, String text) {
    final z = context.z;
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);
    final base = DefaultTextStyle.of(context).style;
    double width(String text, TextStyle style) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: base.merge(style)),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width;
    }

    final number = Text(
      text,
      textScaler: scaler,
      style: numberStyle.copyWith(color: z.ink),
    );
    final unit = Text(
      widget.unit,
      textScaler: scaler,
      style: ZText.small.copyWith(color: z.inkSoft),
    );
    return LayoutBuilder(
      builder: (context, box) {
        final beside =
            width(text, numberStyle) + _gap + width(widget.unit, ZText.small) <=
            box.maxWidth;
        final shrunk = FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: number,
        );
        return beside
            ? Row(
                spacing: _gap,
                children: [
                  Expanded(child: shrunk),
                  unit,
                ],
              )
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Flexible(child: shrunk),
                  FittedBox(fit: BoxFit.scaleDown, child: unit),
                ],
              );
      },
    );
  }

  /// The value with its neighbours, above everything while it turns.
  Widget _turning(BuildContext context) => _wheelOf(null);

  /// The same, which stays and can be used.
  Widget _staying(BuildContext context) => _wheelOf((
    onTurn: _turn,
    onLet: _let,
    onCancel: _cancel,
    onClose: _unpin,
  ));

  Widget _wheelOf(
    ({
      VoidCallback onTurn,
      ValueChanged<double> onLet,
      VoidCallback onCancel,
      VoidCallback onClose,
    })?
    open,
  ) {
    final box = context.findRenderObject()! as RenderBox;
    return NumberWheel(
      motion: _motion,
      link: _link,
      field: Size(box.size.width, widget.height),
      unit: widget.unit,
      equipment: widget.equipment,
      open: open,
    );
  }
}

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
