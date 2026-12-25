import 'package:material_ui/material_ui.dart';

import '../theme/zenith_tokens.dart';
import '../ui/card_flight.dart';

/// A page that comes out of its card: the card flies and grows, the page
/// around it only fades. The swipe back of an iPhone stays as it is.
class CardRoute<T> extends MaterialPageRoute<T> {
  CardRoute({required super.builder});

  static const _there = AlwaysStoppedAnimation(1.0);

  /// Whether [context] is on a page that a card flies into.
  static bool holds(BuildContext context) =>
      ModalRoute.of(context) is CardRoute<Object?>;

  @override
  Duration get transitionDuration => ZMotion.cardOpens;
  @override
  Duration get reverseTransitionDuration => ZMotion.cardCloses;

  /// The page below stays where the card is.
  @override
  bool canTransitionFrom(TransitionRoute<dynamic> previousRoute) => false;

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final swiped = popGestureInProgress;
    return super.buildTransitions(
      context,
      swiped ? animation : _there,
      secondaryAnimation,
      FadeTransition(
        opacity: swiped ? _there : CardLanding.during(animation, 0, 0.6),
        child: child,
      ),
    );
  }
}

/// What lies below the card of a page. It fades in when the card has landed.
class BelowCard extends StatelessWidget {
  const BelowCard({required this.child, super.key});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final route = ModalRoute.of(context);
    final animation = route?.animation;
    if (route is! CardRoute<Object?> || animation == null) return child;
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) => Opacity(
        opacity: route.popGestureInProgress
            ? 1
            : const Interval(0.6, 1).transform(animation.value),
        child: child,
      ),
    );
  }
}
