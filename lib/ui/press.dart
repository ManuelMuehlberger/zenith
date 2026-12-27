import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/zenith_tokens.dart';

/// A button for screen readers, keyboard, switch and finger.
// policy: allow-public-api shared by all components
class ZTap extends StatelessWidget {
  const ZTap({
    required this.label,
    this.value,
    required this.onTap,
    required this.corner,
    required this.child,
    this.onDark = false,
    this.ring,
    this.repeats = false,
    this.selected,
    this.toggled,
    this.expanded,
    this.actions,
    super.key,
  });
  final String label;
  final String? value;
  final VoidCallback? onTap;
  final double corner;
  final Widget child;
  final bool onDark;

  /// See [ZPress.ring].
  final Color? ring;
  final bool repeats;
  final bool? selected;

  /// Set for a row that opens in place.
  final bool? expanded;

  /// Set for a switch, which is then not read as a button.
  final bool? toggled;

  /// What a screen reader can do with it besides a tap.
  final Map<CustomSemanticsAction, VoidCallback>? actions;

  @override
  Widget build(BuildContext context) => Semantics(
    // Its own node, or it merges with the text around it.
    container: true,
    button: toggled == null,
    enabled: onTap != null,
    selected: selected,
    toggled: toggled,
    expanded: expanded,
    label: label,
    value: value,
    onTap: onTap,
    customSemanticsActions: actions,
    excludeSemantics: true,
    child: ZPress(
      onTap: onTap,
      corner: corner,
      onDark: onDark,
      ring: ring,
      repeats: repeats,
      child: child,
    ),
  );
}

/// Shrinks while pressed and shows the outline of keyboard focus (BT7, BT8).
/// It says nothing to screen readers, [ZTap] does. With [repeats], holding
/// calls [onTap] after 400 ms and then every 80 ms.
// policy: allow-public-api shared by all components
class ZPress extends StatefulWidget {
  const ZPress({
    required this.onTap,
    required this.corner,
    required Widget this.child,
    this.onDark = false,
    this.ring,
    this.repeats = false,
    super.key,
  }) : builder = null,
       stillBuilder = null;

  /// [builder] draws the outline itself, with [ZFocusRing], where it does not
  /// go around the whole child.
  const ZPress.custom({
    required this.onTap,
    required Widget Function(bool focused) this.builder,
    super.key,
  }) : child = null,
       stillBuilder = null,
       corner = 0,
       onDark = false,
       ring = null,
       repeats = false;

  /// For a piece that is joined to its neighbour, which must not shrink away
  /// from it: [builder] learns whether it is pressed and shows that itself.
  const ZPress.still({
    required this.onTap,
    required Widget Function(bool focused, bool pressed) builder,
    super.key,
  }) : stillBuilder = builder,
       builder = null,
       child = null,
       corner = 0,
       onDark = false,
       ring = null,
       repeats = false;

  final VoidCallback? onTap;
  final double corner;
  final bool onDark;

  /// The outline of keyboard focus on a card where the text colour of the page
  /// would be hard to see. [onDark] has the accent.
  final Color? ring;
  final bool repeats;
  final Widget? child;
  final Widget Function(bool focused)? builder;
  final Widget Function(bool focused, bool pressed)? stillBuilder;

  @override
  State<ZPress> createState() => _ZPressState();
}

class _ZPressState extends State<ZPress> {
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
  void didUpdateWidget(ZPress old) {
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
      child:
          widget.stillBuilder?.call(_focused, _pressed) ??
          AnimatedScale(
            scale: _pressed ? 0.95 : 1,
            duration: ZMotion.calm(context) ? Duration.zero : ZMotion.press,
            child: _content(context),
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

  Widget _content(BuildContext context) {
    if (widget.builder case final builder?) return builder(_focused);
    final z = context.z;
    return CustomPaint(
      foregroundPainter: _focused
          ? ZFocusRing(
              widget.onDark ? z.accent : widget.ring ?? z.ink,
              widget.corner,
            )
          : null,
      child: widget.child,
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

/// 3 wide, 2 away from the shape. With [inside] it runs along the inner edge,
/// for shapes that reach the sides of the screen.
// policy: allow-public-api shared by all components
class ZFocusRing extends CustomPainter {
  const ZFocusRing(this.color, this.corner, {this.inside = false});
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
  bool shouldRepaint(ZFocusRing old) =>
      color != old.color || corner != old.corner || inside != old.inside;
}
