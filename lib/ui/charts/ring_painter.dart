import 'package:material_ui/material_ui.dart';

import '../../domain/strength_rings.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import 'ring_scene.dart';

/// The colours a [RingPainter] takes from the theme.
typedef RingColors = ({Color ground, Color accent, Color best, Color jump});

/// The colours of the rings in this appearance.
// policy: allow-public-api the rings of the strength page and its card.
RingColors ringColorsOf(BuildContext context) => (
  ground: context.art.rings.ground,
  accent: context.z.accent,
  best: context.z.peachOnDark,
  jump: context.z.goldMark,
);

/// A smooth closed curve through one point for each muscle.
Path _curve(List<double> radii) {
  final n = radii.length;
  Offset at(int i) => RingScene.pointAt(i % n, radii[i % n]);
  const pull = .17;
  final path = Path()..moveTo(at(0).dx, at(0).dy);
  for (var i = 0; i < n; i++) {
    final a = at(i + n - 1), b = at(i), c = at(i + 1), d = at(i + 2);
    final first = b + (c - a) * pull;
    final second = c - (d - b) * pull;
    path.cubicTo(first.dx, first.dy, second.dx, second.dy, c.dx, c.dy);
  }
  return path..close();
}

/// The dot of a muscle: trained, a new best, not trained or a great jump.
void _paintDot(
  Canvas canvas,
  Offset at,
  RingDot dot,
  RingColors colors, [
  double scale = 1,
]) {
  final (radius, color) = switch (dot) {
    RingDot.notTrained => (5.0, colors.ground),
    RingDot.trained => (5.5, colors.accent),
    RingDot.newBest => (7.5, colors.best),
    RingDot.greatJump => (9.0, colors.jump),
  };
  // A soft glow around the gold.
  if (dot == RingDot.greatJump) {
    canvas.drawCircle(
      at,
      15 * scale,
      Paint()..color = colors.jump.withValues(alpha: .28),
    );
  }
  canvas.drawCircle(at, radius * scale, Paint()..color = color);
  final open = dot == RingDot.notTrained;
  canvas.drawCircle(
    at,
    radius * scale,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = (open ? 2.2 : 2.5) * scale
      ..color = open ? RingPalette.openDot : colors.ground,
  );
}

/// Draws a [RingScene], or the part [view] of it.
// policy: allow-public-api the rings of the strength page and its card.
class RingPainter extends CustomPainter {
  const RingPainter({
    required this.scene,
    required this.view,
    required this.colors,
    this.only,
    this.grown = kAlwaysCompleteAnimation,
  }) : super(repaint: grown);

  final RingScene scene;
  final Rect view;
  final RingColors colors;

  /// The one muscle that is not dimmed, as its place around.
  final int? only;

  /// From 0 to 1 while the rings open, over [timeFor].
  final Animation<double> grown;

  /// The time all of [rings] take to open.
  static Duration timeFor(int rings) =>
      ZMotion.ringGrows + ZMotion.ringStagger * (rings < 1 ? 0 : rings - 1);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / view.width);
    canvas.translate(-view.left, -view.top);
    if (scene.week case final week?) _paintWeek(canvas, week);
    if (scene.disc case final disc?) {
      final (scale, alpha) = _opening(0, 1);
      canvas.drawCircle(
        RingScene.centre,
        disc * scale,
        Paint()..color = RingPalette.tones.last.withValues(alpha: alpha),
      );
    }
    _paintLine(canvas);
    for (final mark in scene.marks) {
      final at = RingScene.pointAt(mark.at, mark.radius);
      _paintDot(canvas, at, mark.dot, colors, scene.markScale);
    }
    _paintDim(canvas);
    canvas.restore();
  }

  /// Size and strength of a ring, [after] how many others.
  (double, double) _opening(int after, int rings) {
    final at =
        (grown.value * timeFor(rings).inMicroseconds -
            ZMotion.ringStagger.inMicroseconds * after) /
        ZMotion.ringGrows.inMicroseconds;
    final t = ZMotion.ringCurve.transform(at.clamp(0, 1));
    return (.55 + .45 * t, t.clamp(0, 1));
  }

  /// Orange where the week reaches past the white line, and inside it the
  /// rings, cut off where the week falls short of them.
  void _paintWeek(Canvas canvas, List<double> week) {
    final outline = _curve(week);
    canvas.drawPath(outline, Paint()..color = colors.accent);
    canvas.save();
    canvas.clipPath(outline);
    final count = scene.rings.length;
    for (final (index, ring) in scene.rings.indexed) {
      final (scale, alpha) = _opening(count - 1 - index, count);
      final path = _curve([for (final r in ring.radii) r * scale]);
      canvas.drawPath(
        path,
        Paint()..color = RingPalette.tones[ring.tone].withValues(alpha: alpha),
      );
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = colors.ground.withValues(alpha: alpha),
      );
    }
    canvas.restore();
  }

  void _paintLine(Canvas canvas) {
    if (scene.lineWidth == 0) return;
    canvas.drawCircle(
      RingScene.centre,
      scene.lineRadius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = scene.lineWidth
        ..color = scene.firstLine ? RingPalette.firstLine : RingPalette.average,
    );
  }

  /// A wedge of the ground over every muscle but the chosen one.
  void _paintDim(Canvas canvas) {
    final chosen = only;
    if (chosen == null) return;
    const half = .314;
    final area = Rect.fromCircle(
      center: RingScene.centre,
      radius: RingScene.reach,
    );
    final paint = Paint()..color = colors.ground.withValues(alpha: .6);
    for (var at = 0; at < ringMuscles.length; at++) {
      if (at == chosen) continue;
      canvas.drawArc(area, RingScene.angleOf(at) - half, 2 * half, true, paint);
    }
  }

  @override
  bool shouldRepaint(RingPainter old) =>
      old.scene != scene ||
      old.view != view ||
      old.colors != colors ||
      old.only != only ||
      old.grown != grown;
}

/// The dot of the rings on its own, for the legend.
// policy: allow-public-api the info sheet of the rings.
class RingDotPainter extends CustomPainter {
  const RingDotPainter(this.dot, this.colors);
  final RingDot dot;
  final RingColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final at = size.center(Offset.zero);
    canvas.clipPath(Path()..addOval(Offset.zero & size));
    canvas.drawCircle(at, size.width / 2, Paint()..color = colors.ground);
    _paintDot(canvas, at, dot, colors);
  }

  @override
  bool shouldRepaint(RingDotPainter old) =>
      old.dot != dot || old.colors != colors;
}
