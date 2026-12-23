import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../theme/zenith_tokens.dart';

/// Lets a card move in each time [round] changes, the card at [index] 50 ms
/// after the one before it. A touch ends the movement at once (MO3).
class CardEntrance extends StatefulWidget {
  const CardEntrance({
    required this.round,
    required this.index,
    required this.child,
    super.key,
  });

  /// Zero on the first build, which does not move.
  final int round;
  final int index;
  final Widget child;

  @override
  State<CardEntrance> createState() => _CardEntranceState();
}

class _CardEntranceState extends State<CardEntrance>
    with SingleTickerProviderStateMixin {
  late final _motion = AnimationController(
    vsync: this,
    duration: ZMotion.card + ZMotion.cardStagger * widget.index,
    value: 1,
  );

  /// Stays at the start until it is the turn of this card.
  late final _moved = CurvedAnimation(
    parent: _motion,
    curve: Interval(
      (ZMotion.cardStagger * widget.index).inMicroseconds /
          _motion.duration!.inMicroseconds,
      1,
      curve: ZMotion.settle,
    ),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (ZMotion.calm(context)) _motion.value = 1;
  }

  @override
  void didUpdateWidget(CardEntrance old) {
    super.didUpdateWidget(old);
    if (old.round == widget.round || ZMotion.calm(context)) return;
    unawaited(_motion.forward(from: 0));
  }

  @override
  void dispose() {
    _moved.dispose();
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    // Also between the parts of the card.
    behavior: HitTestBehavior.translucent,
    onPointerDown: (_) => _motion.value = 1,
    child: AnimatedBuilder(
      animation: _moved,
      child: widget.child,
      builder: (context, child) {
        final t = _moved.value;
        return Opacity(
          opacity: t.clamp(0, 1),
          child: Transform.translate(
            offset: Offset(0, 14 * (1 - t)),
            child: Transform.scale(scale: 0.985 + 0.015 * t, child: child),
          ),
        );
      },
    ),
  );
}
