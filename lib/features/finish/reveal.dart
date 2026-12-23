import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../theme/zenith_tokens.dart';

// How the page appears while the cover moves into its card. One controller of
// the page drives all of it, so that nothing plays again when a card is built
// anew after scrolling.

/// The whole reveal: the last to land is the new disc.
final revealTime = ZMotion.drop + ZMotion.folder;

/// The share of [length], starting [delay] into the reveal, that has passed.
double revealed(
  double value,
  Duration delay,
  Duration length, [
  Curve curve = Curves.linear,
]) {
  final time = value * revealTime.inMicroseconds - delay.inMicroseconds;
  return curve.transform((time / length.inMicroseconds).clamp(0.0, 1.0));
}

/// Comes up from below and fades in.
class Rise extends StatelessWidget {
  const Rise({
    required this.reveal,
    required this.child,
    this.order = 0,
    super.key,
  });
  final Animation<double> reveal;

  /// Each starts a little after the one before it.
  final int order;
  final Widget child;

  static const _distance = 36.0;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: reveal,
    child: child,
    builder: (context, child) {
      final shown = revealed(
        reveal.value,
        ZMotion.cardStagger * order,
        ZMotion.folder,
        ZMotion.settle,
      );
      return Opacity(
        opacity: shown,
        child: Transform.translate(
          offset: Offset(0, _distance * (1 - shown)),
          child: child,
        ),
      );
    },
  );
}

/// A medal is stamped on: large and tilted, then past its size and back.
class Stamp extends StatelessWidget {
  const Stamp({required this.reveal, required this.child, super.key});
  final Animation<double> reveal;
  final Widget child;

  static const _tilt = -16 * math.pi / 180;

  static double _scale(double t) => t < 0.55
      ? 2 - 1.07 * (t / 0.55)
      : t < 0.75
      ? 0.93 + 0.1 * ((t - 0.55) / 0.2)
      : 1.03 - 0.03 * ((t - 0.75) / 0.25);

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: reveal,
    child: child,
    builder: (context, child) {
      final t = revealed(
        reveal.value,
        ZMotion.drop,
        ZMotion.folder,
        Curves.easeIn,
      );
      final landed = math.min(1.0, t / 0.55);
      return Opacity(
        opacity: landed,
        child: Transform.rotate(
          angle: _tilt * (1 - landed),
          child: Transform.scale(scale: _scale(t), child: child),
        ),
      );
    },
  );
}

/// The Done button comes up from under the edge.
class SlideUp extends StatelessWidget {
  const SlideUp({required this.reveal, required this.child, super.key});
  final Animation<double> reveal;
  final Widget child;

  static const _distance = 110.0;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: reveal,
    child: child,
    builder: (context, child) => Transform.translate(
      offset: Offset(
        0,
        _distance *
            (1 -
                revealed(
                  reveal.value,
                  Duration.zero,
                  ZMotion.folder,
                  Curves.ease,
                )),
      ),
      child: child,
    ),
  );
}
