import 'package:material_ui/material_ui.dart';

import '../theme/zenith_tokens.dart';

/// One wave of the strength card, with its thickness at each point, in units
/// of a card 366 wide.
typedef CardWave = ({String id, Color color, List<(Offset, double)> points});

/// A card on Insights out of which its page comes. It flies while its page
/// opens and closes, drawn by the [CardLanding] of the same [tag].
// policy: allow-public-api shared by the cards and their pages
class CardFace extends StatelessWidget {
  const CardFace({
    required this.tag,
    required this.words,
    required this.child,
    this.waves = const [],
    super.key,
  });
  final String tag;

  /// What fades out on the way, laid out like the card but without its picture.
  final Widget words;
  final List<CardWave> waves;
  final Widget child;

  /// With less motion the page is just there. Large text lays the cards out
  /// differently, so that they would jump.
  static bool flies(BuildContext context) =>
      !ZMotion.calm(context) &&
      MediaQuery.textScalerOf(context).scale(100) < 130;

  @override
  Widget build(BuildContext context) => HeroMode(
    enabled: flies(context),
    child: Hero(
      tag: tag,
      curve: CardLanding.curve,
      createRectTween: CardLanding.straight,
      child: child,
    ),
  );
}

/// The card at the top of a page that a [CardFace] becomes.
// policy: allow-public-api shared by the cards and their pages
class CardLanding extends StatelessWidget {
  const CardLanding({
    required this.tag,
    required this.flight,
    required this.child,
    super.key,
  });
  final String tag;

  /// The card between both, where `at` runs from 0 on Insights to 1 on the
  /// page. Built once for each flight.
  final Widget Function(
    BuildContext context,
    Animation<double> at,
    CardFace face,
  )
  flight;
  final Widget child;

  static const Curve curve = Curves.easeInOut;

  static Tween<Rect?> straight(Rect? from, Rect? to) =>
      RectTween(begin: from, end: to);

  /// Fades in between two places on the way.
  static Animation<double> during(
    Animation<double> at,
    double from,
    double to,
  ) => at.drive(CurveTween(curve: Interval(from, to)));

  @override
  Widget build(BuildContext context) => HeroMode(
    enabled: CardFace.flies(context),
    child: Hero(
      tag: tag,
      curve: curve,
      createRectTween: straight,
      flightShuttleBuilder: (context, at, _, from, to) {
        final face =
            from.findAncestorWidgetOfExactType<CardFace>() ??
            to.findAncestorWidgetOfExactType<CardFace>();
        if (face == null) return child;
        return ExcludeSemantics(
          child: Material(
            type: MaterialType.transparency,
            child: flight(context, at, face),
          ),
        );
      },
      child: child,
    ),
  );
}

/// The words of the card on their way out.
// policy: allow-public-api shared by the pages
class LeavingWords extends StatelessWidget {
  const LeavingWords({required this.at, required this.child, super.key});
  final Animation<double> at;
  final Widget child;

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: ReverseAnimation(CardLanding.during(at, 0, 1 / 3)),
    child: child,
  );
}
