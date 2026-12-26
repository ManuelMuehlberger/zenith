import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/cover.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/card_art/card_art.dart';
import '../../ui/card_art/card_canvas.dart';
import '../../ui/card_art/sea.dart';
import '../../ui/cover.dart';
import 'home_deck.dart';

/// The picture of a card: its cover, shown as the moment asks for. [restLeft]
/// is the share of the rest still to go.
class DeckArt extends StatelessWidget {
  const DeckArt({
    required this.workout,
    required this.swipe,
    this.restLeft,
    super.key,
  });
  final DeckWorkout workout;
  final ValueListenable<double> swipe;
  final double? restLeft;

  @override
  Widget build(BuildContext context) {
    final cover = workout.cover;
    return switch (workout.moment) {
      null => CardArt(cover, swipe: swipe),
      NextSetMoment(:final next) => switch (restLeft) {
        final left? => _OnSea(
          cover: cover,
          radius: 58,
          sea: 120,
          highest: 28,
          // From above the waves until it is all below them.
          rise: 28 - (1 - left) * 94,
        ),
        null => CardArt(cover, next: next, swipe: swipe),
      },
      DoneMoment() => _Discs([cover], ground: cover.color),
      ReturnMoment() => TweenAnimationBuilder<double>(
        tween: Tween(begin: -40, end: 14),
        duration: ZMotion.calm(context) ? Duration.zero : ZMotion.coverRises,
        curve: Curves.easeOutCubic,
        builder: (context, rise, _) =>
            _OnSea(cover: cover, radius: 72, sea: 130, highest: 14, rise: rise),
      ),
      WeekMoment(:final covers, :final open) => _Discs(
        [...covers, if (open) cover],
        ground: cover.color,
        open: open,
      ),
    };
  }
}

/// Gives [children] the width of the card in units and its height in them.
class _InUnits extends StatelessWidget {
  const _InUnits(this.children);
  final List<Widget> Function(double unit, double height) children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final unit = constraints.maxWidth / cardArtWidth;
      return Stack(
        clipBehavior: Clip.none,
        children: children(unit, constraints.maxHeight / unit),
      );
    },
  );
}

/// A cover as a round disc around [center], in units.
Widget _disc(CoverSpec cover, Offset center, double radius, double unit) =>
    Positioned(
      left: (center.dx - radius) * unit,
      top: (center.dy - radius) * unit,
      child: WorkoutCover(
        cover,
        size: 2 * radius * unit,
        corner: radius * unit,
      ),
    );

/// The cover as a sun over the sea, [rise] above its first waves. The sea is
/// lower on a card with little room, so that the light stays below the words.
class _OnSea extends StatelessWidget {
  const _OnSea({
    required this.cover,
    required this.radius,
    required this.sea,
    required this.highest,
    required this.rise,
  });
  final CoverSpec cover;
  final double radius;

  /// From the lower edge of the card up, if there is room.
  final double sea;

  /// The most that [rise] is.
  final double highest;
  final double rise;

  /// How far the light may reach into the gap below the words.
  static const _gap = 4.0;

  @override
  Widget build(BuildContext context) => _InUnits((unit, height) {
    final y = math.max(height - sea, highest + radius + glowReach - _gap);
    final center = Offset(cardArtWidth / 2, y - rise);
    return [
      Positioned.fill(
        child: CardGlow(color: cover.color, center: center, radius: radius),
      ),
      _disc(cover, center, radius, unit),
      Positioned.fill(
        child: CardSea(color: cover.color, y: y),
      ),
    ];
  });
}

/// One cover large in the middle, or several that overlap from left to right.
/// With [open] the last one is still to be done: faint in an outline.
class _Discs extends StatelessWidget {
  const _Discs(this.covers, {required this.ground, this.open = false});
  final List<CoverSpec> covers;
  final CoverColor ground;
  final bool open;

  static const _radii = [74.0, 74.0, 70.0, 62.0, 58.0, 54.0, 50.0];
  static const _margin = 14.0;

  /// The ring in the colour of the card around each.
  static const _ring = 4.0;

  @override
  Widget build(BuildContext context) => _InUnits((unit, height) {
    final look = context.art.cards.looks[ground.index];
    final count = covers.length;
    final radius = _radii[math.min(count, _radii.length) - 1];
    final y = math.max(radius + 6, (height - cardArtFoot) / 2 + 2);
    final first = count == 1 ? cardArtWidth / 2 : _margin + radius;
    final step = count == 1 ? 0.0 : (cardArtWidth - 2 * first) / (count - 1);
    return [
      for (final (i, cover) in covers.indexed)
        ..._one(
          cover,
          Offset(first + i * step, y),
          radius,
          unit,
          look,
          faint: open && i == count - 1,
        ),
    ];
  });

  List<Widget> _one(
    CoverSpec cover,
    Offset center,
    double radius,
    double unit,
    CardLook look, {
    required bool faint,
  }) {
    Widget circle(double radius, {Color? fill, BorderSide? line}) => Positioned(
      left: (center.dx - radius) * unit,
      top: (center.dy - radius) * unit,
      width: 2 * radius * unit,
      height: 2 * radius * unit,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: fill,
          shape: CircleBorder(side: line ?? BorderSide.none),
        ),
      ),
    );
    return [
      if (covers.length > 1) circle(radius + _ring, fill: look.flat),
      if (faint) ...[
        Positioned.fill(
          child: Opacity(
            opacity: 0.34,
            child: Stack(children: [_disc(cover, center, radius, unit)]),
          ),
        ),
        circle(radius, line: BorderSide(color: look.ink, width: 2.5)),
      ] else
        _disc(cover, center, radius, unit),
    ];
  }
}
