import 'package:material_ui/material_ui.dart';

import '../../theme/zenith_tokens.dart';

/// A button that shrinks while pressed and shows an outline for keyboard and
/// switch focus (BT7, BT8).
// policy: allow-public-api shared by the barbell and the dial
class Press extends StatefulWidget {
  const Press({
    required this.label,
    required this.onTap,
    required this.ring,
    required this.child,
    this.value,
    this.corner = 100,
    super.key,
  });
  final String label;
  final String? value;
  final VoidCallback? onTap;

  /// The colour of the focus outline.
  final Color ring;
  final double corner;
  final Widget child;

  @override
  State<Press> createState() => _PressState();
}

class _PressState extends State<Press> {
  var _down = false;
  var _focused = false;

  void _press(bool down) => setState(() => _down = down);

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    enabled: widget.onTap != null,
    label: widget.label,
    value: widget.value,
    onTap: widget.onTap,
    excludeSemantics: true,
    child: FocusableActionDetector(
      enabled: widget.onTap != null,
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) => widget.onTap?.call(),
        ),
      },
      onShowFocusHighlight: (focused) => setState(() => _focused = focused),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _press(true),
        onTapUp: (_) => _press(false),
        onTapCancel: () => _press(false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _down && widget.onTap != null ? 0.95 : 1,
          duration: ZMotion.calm(context) ? Duration.zero : ZMotion.press,
          child: CustomPaint(
            foregroundPainter: _focused
                ? _Ring(widget.ring, widget.corner)
                : null,
            child: widget.child,
          ),
        ),
      ),
    ),
  );
}

/// 3 wide, 2 away from the button.
class _Ring extends CustomPainter {
  const _Ring(this.color, this.corner);
  final Color color;
  final double corner;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawRRect(
    RRect.fromRectAndRadius(
      (Offset.zero & size).inflate(3.5),
      Radius.circular(corner + 3.5),
    ),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = color,
  );

  @override
  bool shouldRepaint(_Ring old) => old.color != color || old.corner != corner;
}
