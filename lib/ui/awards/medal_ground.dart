import 'package:material_ui/material_ui.dart';

import '../../theme/palettes.dart';
import '../medals.dart';

/// The card below a medal, its colours from the upper left (160 degrees).
/// [tones] are those of `context.art.medals`.
BoxDecoration medalGround(
  MedalGround ground,
  double corner, {
  MedalTones tones = MedalTones.light,
}) => BoxDecoration(
  borderRadius: BorderRadius.circular(corner),
  gradient: LinearGradient(
    begin: const Alignment(-0.34, -0.94),
    end: const Alignment(0.34, 0.94),
    colors: ground.colorsIn(tones),
  ),
);
