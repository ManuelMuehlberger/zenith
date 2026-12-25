import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../domain/insights.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import 'sun_layout.dart';

/// The name of a layer: where its right end stands and how it leans with the
/// slope.
typedef LayerName = ({
  String text,
  int layer,
  Offset at,
  double angle,
  TextScaler scaler,
});

/// Above and below the baseline, as parts of the text size.
const _ascent = 10 / 13;
const _descent = 3 / 13;

TextPainter nameText(String text, int layer, TextScaler scaler) => TextPainter(
  text: TextSpan(
    text: text,
    style: ZText.tiny.copyWith(
      color: SunPalette.names[layer],
      fontVariations: const [FontVariation('wght', 650)],
    ),
  ),
  textDirection: TextDirection.ltr,
  textScaler: scaler,
)..layout();

/// The names that fit into their layers. A name that does not fit is shortened
/// to its first word, else left out. When large text would leave some out, they
/// are all written without it, if more fit then. Each stays inside its own
/// layer, so it touches neither the sun nor another name.
List<LayerName> layerNames(SunLayout layout, TextScaler scaler) {
  if (layout.report.first == null) return const [];
  final large = _names(layout, scaler);
  if (large.length == MountainLayer.values.length) return large;
  final plain = _names(layout, TextScaler.noScaling);
  return plain.length > large.length ? plain : large;
}

List<LayerName> _names(SunLayout layout, TextScaler scaler) => [
  for (final layer in MountainLayer.values)
    ?_fit(layout, layer.index, layer.label, scaler) ??
        (layer.label.contains(',')
            ? _fit(layout, layer.index, layer.label.split(',').first, scaler)
            : null),
];

LayerName? _fit(SunLayout layout, int layer, String text, TextScaler scaler) {
  final painter = nameText(text, layer, scaler);
  final wide = painter.width;
  painter.dispose();
  final size = scaler.scale(13);
  final right = layout.width - 12 * layout.scale;
  if (wide > right) return null;
  // Off the edge of the card with its round corner.
  final foot = layout.height - 5 * layout.scale;
  const samples = 8;
  final edges = [
    for (var i = 0; i <= samples; i++)
      (
        over: layout.edgeAt(right - wide + wide * i / samples, layer),
        under: layer == 0
            ? foot
            : layout.edgeAt(right - wide + wide * i / samples, layer - 1),
      ),
  ];
  var room = 0.5;
  LayerName? best;
  for (var step = -40; step <= 2; step++) {
    final slope = step * 0.02;
    var top = double.negativeInfinity;
    var bottom = double.infinity;
    for (final (i, edge) in edges.indexed) {
      final lean = (i - samples) / samples * wide * slope;
      top = max(top, edge.over + size * _ascent - lean);
      bottom = min(bottom, edge.under - size * _descent - lean);
    }
    // Half of what is left over on each side.
    if ((bottom - top) / 2 <= room + 0.01) continue;
    room = (bottom - top) / 2;
    best = (
      text: text,
      layer: layer,
      at: Offset(right, (top + bottom) / 2),
      angle: atan(slope),
      scaler: scaler,
    );
  }
  return best;
}
