import 'dart:math' as math;
import 'dart:ui';

/// A whole ring around [center], to be stroked.
///
/// Built as two halves, because `addArc` gives an empty path for a full turn
/// at many start angles, so a ring that turns would come and go. In halves it
/// is also drawn like the rings with cuts, not as a circle of its own.
Path ringPath(Offset center, double radius) {
  final bounds = Rect.fromCircle(center: center, radius: radius);
  return Path()
    ..arcTo(bounds, 0, math.pi, true)
    ..arcTo(bounds, math.pi, math.pi, false)
    ..close();
}
