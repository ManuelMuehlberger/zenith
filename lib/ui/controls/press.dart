part of '../controls.dart';

/// The design spaces no letters unless a style says so. Without this, Material
/// adds its own spacing to the body styles.
final _noSpacing = ZText.body.copyWith(letterSpacing: 0);

/// A button for screen readers, keyboard, switch and finger.
class _Tap extends StatelessWidget {
  const _Tap({
    required this.label,
    required this.onTap,
    required this.corner,
    required this.child,
    this.onDark = false,
    this.repeats = false,
    this.selected,
    this.toggled,
  });
  final String label;
  final VoidCallback? onTap;
  final double corner;
  final Widget child;
  final bool onDark;
  final bool repeats;
  final bool? selected;

  /// Set for a switch, which is then not read as a button.
  final bool? toggled;

  @override
  Widget build(BuildContext context) => Semantics(
    button: toggled == null,
    enabled: onTap != null,
    selected: selected,
    toggled: toggled,
    label: label,
    onTap: onTap,
    excludeSemantics: true,
    child: _Press(
      onTap: onTap,
      corner: corner,
      onDark: onDark,
      repeats: repeats,
      child: DefaultTextStyle.merge(style: _noSpacing, child: child),
    ),
  );
}

/// Pressed and focused like the cards and rows of surfaces.dart. With
/// [repeats], holding calls [onTap] after 400 ms and then every 80 ms.
class _Press extends StatefulWidget {
  const _Press({
    required this.onTap,
    required this.corner,
    required this.child,
    required this.onDark,
    required this.repeats,
  });
  final VoidCallback? onTap;
  final double corner;
  final bool onDark;
  final bool repeats;
  final Widget child;

  @override
  State<_Press> createState() => _PressState();
}

class _PressState extends State<_Press> {
  static const _delay = Duration(milliseconds: 400);
  static const _interval = Duration(milliseconds: 80);

  var _pressed = false;
  var _focused = false;
  Timer? _repeat;

  void _setPressed(bool pressed) => setState(() => _pressed = pressed);

  void _startRepeat() {
    _setPressed(true);
    widget.onTap?.call();
    _repeat = Timer.periodic(_interval, (_) => widget.onTap?.call());
  }

  void _stopRepeat() {
    if (_repeat == null) return;
    _repeat!.cancel();
    _repeat = null;
    _setPressed(false);
  }

  @override
  void didUpdateWidget(_Press old) {
    super.didUpdateWidget(old);
    // The end of the range is reached while held.
    if (widget.onTap == null) {
      _repeat?.cancel();
      _repeat = null;
      _pressed = false;
    }
  }

  @override
  void dispose() {
    _repeat?.cancel();
    _repeat = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final onTap = widget.onTap;
    final enabled = onTap != null;
    Widget result = GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTapDown: enabled ? (_) => _setPressed(true) : null,
      onTapUp: enabled ? (_) => _setPressed(false) : null,
      onTapCancel: enabled ? () => _setPressed(false) : null,
      onTap: onTap,
      child: AnimatedScale(
        scale: _pressed ? 0.95 : 1,
        duration: ZMotion.calm(context) ? Duration.zero : ZMotion.press,
        child: CustomPaint(
          foregroundPainter: _focused
              ? _FocusRing(
                  widget.onDark ? context.z.accent : context.z.ink,
                  widget.corner,
                )
              : null,
          child: widget.child,
        ),
      ),
    );
    if (widget.repeats) result = _holdable(result);
    return FocusableActionDetector(
      enabled: enabled,
      mouseCursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
      onShowFocusHighlight: (focused) => setState(() => _focused = focused),
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            widget.onTap?.call();
            return null;
          },
        ),
      },
      child: result,
    );
  }

  Widget _holdable(Widget child) => Listener(
    onPointerUp: (_) => _stopRepeat(),
    onPointerCancel: (_) => _stopRepeat(),
    child: RawGestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      gestures: {
        LongPressGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
              () => LongPressGestureRecognizer(duration: _delay),
              (recognizer) => recognizer.onLongPress = widget.onTap == null
                  ? null
                  : _startRepeat,
            ),
      },
      child: child,
    ),
  );
}

/// 3 wide, 2 away from the shape.
class _FocusRing extends CustomPainter {
  const _FocusRing(this.color, this.corner);
  final Color color;
  final double corner;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawRRect(
    RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(corner),
    ).inflate(3.5),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = color,
  );

  @override
  bool shouldRepaint(_FocusRing old) =>
      color != old.color || corner != old.corner;
}
