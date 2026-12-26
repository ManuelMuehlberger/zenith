import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/zenith_tokens.dart';
import 'deck_card.dart';
import 'deck_swipe.dart';

/// The cards side by side, one after the other into the middle, the next one
/// visible at the edge. It reaches over the page margin to the screen edges.
class WorkoutDeck extends StatefulWidget {
  const WorkoutDeck({
    required this.cards,
    required this.last,
    this.front,
    super.key,
  });
  final List<Widget> cards;

  /// What the first card stands for. The deck goes back to it when it changes.
  final Object? front;

  /// The narrow card at the end.
  final Widget last;

  /// What a card leaves of the screen for the margin and its neighbour.
  static const double _rest = 68;

  @override
  State<WorkoutDeck> createState() => _WorkoutDeckState();
}

class _WorkoutDeckState extends State<WorkoutDeck> {
  final _scroll = ScrollController();

  @override
  void didUpdateWidget(WorkoutDeck oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.front == widget.front) return;
    // The cards listen to the scrolling, so not while they are built.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scroll.hasClients) _scroll.jumpTo(0);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth + 2 * ZSize.margin;
      final card = width - WorkoutDeck._rest;
      final stride = card + ZSize.gap;
      // Where the first card would have to scroll to be in the middle.
      final first = ZSize.margin + card / 2 - width / 2;
      return OverflowBox(
        minWidth: width,
        maxWidth: width,
        fit: OverflowBoxFit.deferToChild,
        child: SingleChildScrollView(
          key: const PageStorageKey('home-deck'),
          controller: _scroll,
          scrollDirection: Axis.horizontal,
          // Keeps the focus outline whole.
          clipBehavior: Clip.none,
          padding: const EdgeInsets.symmetric(horizontal: ZSize.margin),
          physics: _SnapPhysics(
            stride: stride,
            count: widget.cards.length,
            first: first,
          ),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: ZSize.gap,
              children: [
                for (final (i, child) in widget.cards.indexed)
                  SizedBox(
                    width: card,
                    child: DeckSwipe(
                      scroll: _scroll,
                      stop: first + i * stride,
                      stride: stride,
                      child: child,
                    ),
                  ),
                SizedBox(width: EmptyWorkoutCard.width, child: widget.last),
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// Comes to rest with a card in the middle, or at the end.
class _SnapPhysics extends ScrollPhysics {
  const _SnapPhysics({
    required this.stride,
    required this.count,
    required this.first,
    super.parent,
  });
  final double stride;
  final int count;
  final double first;

  @override
  _SnapPhysics applyTo(ScrollPhysics? ancestor) => _SnapPhysics(
    stride: stride,
    count: count,
    first: first,
    parent: buildParent(ancestor),
  );

  double _target(ScrollMetrics position, double velocity) {
    final end = position.maxScrollExtent;
    final stops = [
      for (var i = 0; i < count; i++)
        (first + i * stride).clamp(position.minScrollExtent, end),
      end,
    ];
    final tolerance = toleranceFor(position);
    final here = position.pixels;
    if (velocity > tolerance.velocity) {
      return stops.firstWhere(
        (stop) => stop > here + tolerance.distance,
        orElse: () => end,
      );
    }
    if (velocity < -tolerance.velocity) {
      return stops.lastWhere(
        (stop) => stop < here - tolerance.distance,
        orElse: () => position.minScrollExtent,
      );
    }
    return stops.reduce(
      (a, b) => math.min((a - here).abs(), (b - here).abs()) == (a - here).abs()
          ? a
          : b,
    );
  }

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    // Beyond an end the platform brings it back.
    if (position.outOfRange) {
      return super.createBallisticSimulation(position, velocity);
    }
    final target = _target(position, velocity);
    final tolerance = toleranceFor(position);
    if ((target - position.pixels).abs() < tolerance.distance) return null;
    return ScrollSpringSimulation(
      spring,
      position.pixels,
      target,
      velocity,
      tolerance: tolerance,
    );
  }

  @override
  bool get allowImplicitScrolling => false;
}
