import 'package:material_ui/material_ui.dart';

import '../../domain/exercise.dart';
import '../../domain/profile.dart';
import '../../domain/weight_step.dart';
import '../../domain/wording.dart';
import 'barbell.dart';
import 'ruler.dart';

/// Picks the weight the way the equipment is loaded. The title, the number and
/// minus and plus belong to the screen.
///
/// The barbell belongs in a sheet: its dark band reaches 20 beyond both sides.
class ZWeightPicker extends StatelessWidget {
  const ZWeightPicker({
    required this.equipment,
    required this.kg,
    required this.unit,
    required this.onChanged,
    this.loadsPlates = false,
    this.onLoadsPlates,
    this.colours = PlateColours.zenith,
    this.platesOff = const [],
    this.plates,
    this.onPlates,
    super.key,
  });
  final Equipment equipment;
  final double kg;
  final WeightUnit unit;
  final ValueChanged<double> onChanged;

  /// Whether a machine is loaded with plates.
  final bool loadsPlates;

  /// Shows the switch for it.
  final ValueChanged<bool>? onLoadsPlates;
  final PlateColours colours;

  /// The plate sizes that are not offered, in the shown unit.
  final List<double> platesOff;

  /// The plates of one side as they were tapped, in the shown unit.
  final List<double>? plates;
  final ValueChanged<List<double>>? onPlates;

  @override
  Widget build(BuildContext context) {
    if (equipment == Equipment.barbell) {
      return BarbellPicker(kg: kg, unit: unit, onChanged: onChanged);
    }
    return ZRuler(
      value: shownWeight(kg, unit),
      grid: weightGrid(equipment, unit),
      min: 0,
      max: heaviestShown,
      format: numberText,
      label: 'Weight',
      onChanged: (value) => onChanged(value / weightIn(1, unit)),
    );
  }
}
