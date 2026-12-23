part of '../navigation.dart';

/// Shrinks while pressed. [builder] puts the outline of keyboard focus around
/// the shape that should carry it, with [_FocusRing].
class _Press extends StatefulWidget {
  const _Press({required this.onTap, required this.builder});
  final VoidCallback onTap;
  final Widget Function(bool focused) builder;

  @override
  State<_Press> createState() => _PressState();
}

class _PressState extends State<_Press> {
  var _pressed = false;
  var _focused = false;

  void _setPressed(bool pressed) => setState(() => _pressed = pressed);

  @override
  Widget build(BuildContext context) => FocusableActionDetector(
    mouseCursor: SystemMouseCursors.click,
    onShowFocusHighlight: (focused) => setState(() => _focused = focused),
    actions: {
      ActivateIntent: CallbackAction<ActivateIntent>(
        onInvoke: (_) {
          widget.onTap();
          return null;
        },
      ),
    },
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTapDown: (_) => _setPressed(true),
      onTapUp: (_) => _setPressed(false),
      onTapCancel: () => _setPressed(false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? 0.95 : 1,
        duration: ZMotion.calm(context) ? Duration.zero : ZMotion.press,
        child: widget.builder(_focused),
      ),
    ),
  );
}

/// 3 wide, 2 away from the shape. With [inside] it runs along the inner edge,
/// for shapes that reach the sides of the screen.
class _FocusRing extends CustomPainter {
  const _FocusRing(this.color, this.corner, {this.inside = false});
  final Color color;
  final double corner;
  final bool inside;

  @override
  void paint(Canvas canvas, Size size) {
    final shape = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(corner),
    );
    canvas.drawRRect(
      inside ? shape.deflate(3.5) : shape.inflate(3.5),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_FocusRing old) =>
      color != old.color || corner != old.corner || inside != old.inside;
}
