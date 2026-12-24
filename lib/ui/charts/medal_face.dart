import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../theme/palettes.dart';

/// A flat disc with its rings and the light on it, shared by medals and the
/// discs of the weekly goal.
// policy: allow-public-api shared by the chart components
void paintDisc(Canvas canvas, Rect rect, Color base) {
  final centre = rect.center;
  final radius = rect.width / 2;
  void layer(Shader shader) =>
      canvas.drawCircle(centre, radius, Paint()..shader = shader);

  canvas.drawCircle(centre, radius, Paint()..color = base);
  layer(_sheen(rect));
  layer(
    RadialGradient(
      colors: [base, base.withValues(alpha: 0)],
      stops: const [0.3, 0.64],
    ).createShader(rect),
  );
  layer(_rings(rect));
}

Color _clear(Color color) => color.withValues(alpha: 0);

/// Light that runs around the disc. It starts 15 degrees right of the top.
Shader _sheen(Rect rect) => SweepGradient(
  transform: const GradientRotation(-75 * math.pi / 180),
  colors: [
    _clear(MedalPalette.sheen),
    MedalPalette.sheen,
    _clear(MedalPalette.sheen),
    _clear(MedalPalette.dusk),
    MedalPalette.dusk,
    _clear(MedalPalette.dusk),
    _clear(MedalPalette.glint),
    MedalPalette.glint,
    _clear(MedalPalette.glint),
    _clear(MedalPalette.shadeSoft),
    MedalPalette.shadeSoft,
    _clear(MedalPalette.shadeSoft),
  ],
  stops: const [0, .09, .2, .2, .38, .47, .47, .56, .68, .68, .86, 1],
).createShader(rect);

/// Two grooves, each a dark and a light edge.
Shader _rings(Rect rect) => RadialGradient(
  colors: [
    _clear(MedalPalette.shade),
    _clear(MedalPalette.shade),
    MedalPalette.shade,
    MedalPalette.highlight.withValues(alpha: 0.28),
    _clear(MedalPalette.highlight),
    _clear(MedalPalette.groove),
    MedalPalette.groove,
    MedalPalette.rimLight,
    _clear(MedalPalette.rimLight),
  ],
  stops: const [0, .66, .67, .70, .72, .88, .89, .92, .94],
).createShader(rect);
