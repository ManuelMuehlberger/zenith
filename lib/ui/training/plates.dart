import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../domain/profile.dart';
import '../../domain/weight_step.dart';
import '../../domain/wording.dart';
import '../../theme/palettes.dart';

/// What plates hang on: the bar, a machine whose own weight is not counted, a
/// bar that takes them on one end only, or a belt.
// policy: allow-public-api tested plate maths of the pickers
enum PlateRig {
  bar(sides: 2, hasBar: true),
  machine(sides: 2),

  /// A machine that is loaded on one side.
  oneSide(sides: 1),
  oneEnd(sides: 1, hasBar: true),
  belt(sides: 1);

  const PlateRig({required this.sides, this.hasBar = false});
  final int sides;
  final bool hasBar;

  /// The weight without plates: 20 kg or 45 lb for the bar (UN3).
  double base(WeightUnit unit) => hasBar ? barWeight(unit) : 0;

  /// The weight with [load] on each side.
  double total(List<double> load, WeightUnit unit) =>
      base(unit) + sides * load.fold(0.0, (sum, plate) => sum + plate);
}

/// The plate sizes of [unit], heaviest first.
List<double> plateSizes(WeightUnit unit) => unit == WeightUnit.kg
    ? const [25, 20, 15, 10, 5, 2.5, 1.25]
    : const [45, 35, 25, 10, 5, 2.5];

/// The place of [weight] in the colours and drawn sizes of plates, which are
/// listed by the sizes in kg. Pounds have no third size and keep their looks.
// policy: allow-public-api shared by the drawings of plates
int plateKind(double weight, WeightUnit unit) {
  final place = max(0, plateSizes(unit).indexOf(weight));
  return unit == WeightUnit.lb && place > 1 ? place + 1 : place;
}

/// The fewest plates of [sizes] that make [amount], heaviest first. Where
/// nothing makes it, those of the nearest lower weight.
// policy: allow-public-api tested plate maths of the pickers
List<double> fewestPlates(double amount, Iterable<double> sizes) {
  if (sizes.isEmpty) return [];
  final offered = sizes.toList()..sort((a, b) => b.compareTo(a));
  // Counted in hundredths, so that no rounding adds up, and in the largest part
  // that all sizes share.
  final hundredths = [for (final size in offered) (size * 100).round()];
  final part = hundredths.reduce((a, b) => a.gcd(b));
  final steps = [for (final size in hundredths) size ~/ part];
  final room = max(0, (amount * 100 + 1e-6) ~/ part);
  final count = List<int?>.filled(room + 1, null)..[0] = 0;
  final last = List<int>.filled(room + 1, 0);
  var reached = 0;
  for (var filled = 1; filled <= room; filled++) {
    for (var plate = 0; plate < steps.length; plate++) {
      if (steps[plate] > filled) continue;
      final rest = count[filled - steps[plate]];
      if (rest == null || rest + 1 >= (count[filled] ?? room + 1)) continue;
      count[filled] = rest + 1;
      last[filled] = plate;
      reached = filled;
    }
  }
  final load = [
    for (var at = reached; at > 0; at -= steps[last[at]]) offered[last[at]],
  ];
  return load..sort((a, b) => b.compareTo(a));
}

/// The plates of one side for [kg], from the inside out, as numbers of [unit].
///
/// Sizes in [off] are not used. [kept] are the plates that were tapped: they
/// stay as long as they weigh what is shown for [kg] (UN7). Else it takes the
/// fewest plates, and for a weight that cannot be loaded the nearest lower one
/// (UN3).
// policy: allow-public-api tested plate maths of the pickers
List<double> plateLoad(
  double kg,
  WeightUnit unit, {
  PlateRig rig = PlateRig.bar,
  List<double> off = const [],
  List<double>? kept,
}) {
  // Of the number that is shown, so that both say the same.
  final shown = shownWeight(kg, unit);
  final sizes = [
    for (final size in plateSizes(unit))
      if (!off.contains(size)) size,
  ];
  if (kept != null &&
      kept.every(sizes.contains) &&
      (rig.total(kept, unit) - shown).abs() < 1e-6) {
    return kept;
  }
  return fewestPlates((shown - rig.base(unit)) / rig.sides, sizes);
}

/// The colour of the plate of [weight] and of the number on it.
// policy: allow-public-api shared by the drawings of plates
(Color, Color) plateLook(PlateColours colours, double weight, WeightUnit unit) {
  final looks = switch (colours) {
    PlateColours.zenith => PlatePalette.zenith,
    PlateColours.competition => PlatePalette.competition,
    PlateColours.iron => PlatePalette.iron,
  };
  return looks[plateKind(weight, unit)];
}
