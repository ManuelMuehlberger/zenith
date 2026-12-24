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
  // Of the number that is shown, so that both say the same.
  final side = max(
    0,
    ((shownWeight(kg, unit) - _bar(unit)) / 2 / smallest + 1e-6).floor(),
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

/// What the bar and its plates weigh for [kg], as a number of [unit]. A weight
/// below the empty bar has no plates and stays as it is.
// policy: allow-public-api tested plate maths of the barbell
double loadedWeight(double kg, WeightUnit unit) {
  final shown = shownWeight(kg, unit);
  if (shown < _bar(unit)) return shown;
  final plates = platesOf(unit);
  return plateLoad(
    kg,
    unit,
  ).fold(_bar(unit), (sum, plate) => sum + 2 * plates[plate].$1);
}

double _bar(WeightUnit unit) => unit == WeightUnit.kg ? 20 : 45;

// policy: allow-public-api tested plate maths of the barbell
List<(double, Color)> platesOf(WeightUnit unit) =>
    unit == WeightUnit.kg ? PlatePalette.kg : PlatePalette.lb;
