import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/zenith_tokens.dart';
import '../../ui/card_snap.dart';

/// What an exercise looks like: one card as wide as the page, or several side
/// by side like the workouts on Home, the next one visible at the edge. A video
/// goes first, then a picture, then the muscles.
class MediaDeck extends StatefulWidget {
  const MediaDeck({required this.cards, super.key});
  final List<Widget> cards;

  @override
  State<MediaDeck> createState() => _MediaDeckState();
}

class _MediaDeckState extends State<MediaDeck> {
  /// What a card leaves of the screen for the margin and its neighbour, as on
  /// Home.
  static const double _rest = 68;

  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// A tap on the edge of a card brings it into the middle.
  void _show(double stop) {
    final position = _scroll.position;
    final target = stop.clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (ZMotion.calm(context)) {
      _scroll.jumpTo(target);
      return;
    }
    unawaited(
      _scroll.animateTo(target, duration: ZMotion.card, curve: ZMotion.settle),
    );
  }

  @override
  Widget build(BuildContext context) => widget.cards.length == 1
      ? widget.cards.single
      : LayoutBuilder(
          builder: (context, constraints) =>
              _deck(constraints.maxWidth + 2 * ZSize.margin),
        );

  /// Reaches over the page margin to the screen edges.
  Widget _deck(double width) {
    final card = width - _rest;
    final stride = card + ZSize.gap;
    // Where the first card would have to scroll to be in the middle.
    final first = ZSize.margin + card / 2 - width / 2;
    return OverflowBox(
      minWidth: width,
      maxWidth: width,
      fit: OverflowBoxFit.deferToChild,
      child: SingleChildScrollView(
        key: const PageStorageKey('media-deck'),
        controller: _scroll,
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        padding: const EdgeInsets.symmetric(horizontal: ZSize.margin),
        physics: CardSnapPhysics(
          stride: stride,
          count: widget.cards.length,
          first: first,
        ),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: ZSize.gap,
            children: [
              for (final (index, child) in widget.cards.indexed)
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  // A screen reader scrolls to the card by itself.
                  excludeFromSemantics: true,
                  onTap: () => _show(first + index * stride),
                  child: SizedBox(width: card, child: child),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
