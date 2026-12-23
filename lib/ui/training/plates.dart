import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../domain/profile.dart';
import '../../domain/wording.dart';
import '../../theme/palettes.dart';

/// The plates of one side of the bar for [kg], heaviest first, as places in the
/// plate list of [unit]. The bar is 20 kg or 45 lb. It takes the fewest plates,
/// and for a weight that cannot be loaded the nearest lower one (UN3).
// policy: allow-public-api tested plate maths of the barbell
List<int> plateLoad(double kg, WeightUnit unit) {
  final plates = platesOf(unit);
  final smallest = plates.last.$1;
  // Counted in the smallest plate, so that no rounding adds up.
  final sizes = [for (final (weight, _) in plates) (weight / smallest).round()];
  final bar = unit == WeightUnit.kg ? 20 : 45;
  final side = max(
    0,
    ((weightIn(kg, unit) - bar) / 2 / smallest + 1e-6).floor(),
  );
  final fewest = <List<int>>[[]];
  for (var filled = 1; filled <= side; filled++) {
    List<int>? best;
    for (var plate = 0; plate < sizes.length; plate++) {
      if (sizes[plate] > filled) continue;
      final rest = fewest[filled - sizes[plate]];
      if (best == null || rest.length + 1 < best.length) {
        best = [plate, ...rest];
      }
    }
    fewest.add(best!);
  }
  return fewest[side]..sort();
}

// policy: allow-public-api tested plate maths of the barbell
List<(double, Color)> platesOf(WeightUnit unit) =>
    unit == WeightUnit.kg ? PlatePalette.kg : PlatePalette.lb;
