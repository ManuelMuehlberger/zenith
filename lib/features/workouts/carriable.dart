import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/zenith_tokens.dart';
import 'carry.dart';

/// The part of a card or folder that can be held to carry it away. Taps and
/// scrolling go on working, they are over before it is lifted.
class Carriable extends StatelessWidget {
  const Carriable({
    required this.id,
    required this.carry,
    required this.onPick,
    required this.child,
    super.key,
  });
  final String id;
  final Carry carry;

  /// Gets the context of this widget and where the finger is.
  final void Function(BuildContext context, Offset at) onPick;

  final Widget child;

  /// A second finger can hold another one, which is then not carried.
  bool get _mine => carry.held?.id == id;

  @override
  Widget build(BuildContext context) => RawGestureDetector(
    excludeFromSemantics: true,
    gestures: {
      LongPressGestureRecognizer:
          GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
            () => LongPressGestureRecognizer(duration: ZMotion.lift),
            (press) => press
              ..onLongPressStart = ((d) => onPick(context, d.globalPosition))
              ..onLongPressMoveUpdate = ((d) {
                if (_mine) carry.follow(d.globalPosition);
              })
              ..onLongPressEnd = ((_) {
                if (_mine) carry.drop();
              })
              ..onLongPressCancel = (() {
                if (_mine) carry.giveUp();
              }),
          ),
    },
    child: child,
  );
}

/// What is carried, above everything else. It is a little smaller and tilted,
/// and small over what is closed, so that the name below can be read.
class CarriedCard extends StatelessWidget {
  const CarriedCard({required this.carry, required this.child, super.key});
  final Carry carry;
  final Widget child;

  static const _tilt = -0.004;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: ListenableBuilder(
        listenable: Listenable.merge([carry, carry.finger, carry.settling]),
        child: Material(type: MaterialType.transparency, child: child),
        builder: (context, child) => Stack(children: [_placed(context, child)]),
      ),
    ),
  );

  Widget _placed(BuildContext context, Widget? child) {
    final held = carry.held;
    if (held == null) return const SizedBox.shrink();
    final at = carry.at;
    final small = carry.isSmall;
    final lands = carry.settling.value > 0;
    final time = ZMotion.calm(context) ? Duration.zero : ZMotion.press;
    return Positioned(
      left: at.dx,
      top: at.dy,
      width: held.size.width,
      child: Opacity(
        opacity: small ? 1 - carry.settling.value : 1,
        child: AnimatedSlide(
          offset: Offset(0, small && !lands ? -52 / held.size.height : 0),
          duration: time,
          child: AnimatedScale(
            scale: small ? (lands ? 0.3 : 0.6) : (lands ? 1 : 0.95),
            alignment: Alignment(
              (2 * held.grip.dx / held.size.width - 1).clamp(-1, 1),
              0,
            ),
            duration: time,
            child: AnimatedRotation(
              turns: lands ? 0 : _tilt,
              duration: time,
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
