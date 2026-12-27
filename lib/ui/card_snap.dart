import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Cards side by side: comes to rest with one in the middle, or at the end.
// policy: allow-public-api the cards of Home and of an exercise
class CardSnapPhysics extends ScrollPhysics {
  const CardSnapPhysics({
    required this.stride,
    required this.count,
    required this.first,
    super.parent,
  });

  /// From one card to the next.
  final double stride;
  final int count;

  /// Where the first card would have to scroll to be in the middle.
  final double first;

  @override
  CardSnapPhysics applyTo(ScrollPhysics? ancestor) => CardSnapPhysics(
    stride: stride,
    count: count,
    first: first,
    parent: buildParent(ancestor),
  );

  /// Flutter keeps the old physics of a row when the new ones have the same
  /// type, unless this says otherwise: after a change of the cards they would
  /// still come to rest where the old ones were.
  @override
  bool shouldUpdate(CardSnapPhysics old) =>
      super.shouldUpdate(old) ||
      (old.stride, old.count, old.first) != (stride, count, first);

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
