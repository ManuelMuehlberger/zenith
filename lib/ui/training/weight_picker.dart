import 'package:material_ui/material_ui.dart';

import '../../domain/dumbbells.dart';
import '../../domain/exercise.dart';
import '../../domain/plate_machine.dart';
import '../../domain/profile.dart';
import '../../theme/zenith_tokens.dart';
import '../controls.dart';
import '../press.dart';
import 'dumbbell_picker.dart';
import 'plate_picker.dart';
import 'plates.dart';
import 'stack_picker.dart';

/// Picks the weight the way the equipment is loaded. The title, the number and
/// minus and plus belong to the screen.
///
/// The drawings reach 20 beyond both sides, over the padding of a sheet.
class ZWeightPicker extends StatelessWidget {
  const ZWeightPicker({
    required this.equipment,
    required this.kg,
    required this.unit,
    required this.onChanged,
    this.loadsPlates = false,
    this.machine = PlateMachine.arm,
    this.onLoadsPlates,
    this.colours = PlateColours.zenith,
    this.platesOff = const [],
    this.plates,
    this.onPlates,
    this.dumbbells,
    this.onDumbbells,
    this.room = double.infinity,
    super.key,
  });
  final Equipment equipment;
  final double kg;
  final WeightUnit unit;

  /// Takes the picked weight in kg, whatever the [unit].
  final ValueChanged<double> onChanged;

  /// Whether a machine is loaded with plates.
  final bool loadsPlates;

  /// Which machine is drawn when it takes plates. On a
  /// [PlateMachine.floorBar] a barbell takes them on one end only.
  final PlateMachine machine;

  /// Shows the switch for it.
  final ValueChanged<bool>? onLoadsPlates;
  final PlateColours colours;

  /// The plate sizes that are not offered, in the shown unit.
  final List<double> platesOff;

  /// The plates of one side as they were tapped, in the shown unit.
  final List<double>? plates;
  final ValueChanged<List<double>>? onPlates;

  /// The dumbbells of the gym, and what opens them.
  final Dumbbells? dumbbells;
  final VoidCallback? onDumbbells;

  /// The height there is. The drawings get shorter to fit in.
  final double room;

  Widget _plates(PlateRig rig) => PlatePicker(
    rig: rig,
    machine: machine,
    kg: kg,
    unit: unit,
    onChanged: onChanged,
    colours: colours,
    off: platesOff,
    kept: plates,
    onPlates: onPlates,
    room: _left,
  );

  bool get _asksForPlates =>
      equipment == Equipment.machine && onLoadsPlates != null;

  /// The height without the switch.
  double get _left => room - (_asksForPlates ? ZSize.button + 15 : 0);

  Widget get _picker => switch (equipment) {
    Equipment.barbell when machine == PlateMachine.floorBar => _plates(
      PlateRig.oneEnd,
    ),
    Equipment.barbell => _plates(PlateRig.bar),
    Equipment.bodyweight => _plates(PlateRig.belt),
    Equipment.machine when loadsPlates => _plates(PlateRig.machine),
    Equipment.machine || Equipment.cable => StackPicker(
      equipment: equipment,
      kg: kg,
      unit: unit,
      onChanged: onChanged,
      room: _left,
    ),
    Equipment.dumbbell => DumbbellPicker(
      kg: kg,
      unit: unit,
      onChanged: onChanged,
      dumbbells: dumbbells,
      onSizes: onDumbbells,
      room: room,
    ),
  };

  @override
  Widget build(BuildContext context) {
    if (!_asksForPlates) return _picker;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Above the picker, so that it is seen without scrolling.
        _TakesPlates(value: loadsPlates, onChanged: onLoadsPlates!),
        const SizedBox(height: 14),
        _picker,
      ],
    );
  }
}

/// The switch of a machine that takes plates. The whole row toggles it.
class _TakesPlates extends StatelessWidget {
  const _TakesPlates({required this.value, required this.onChanged});
  final bool value;
  final ValueChanged<bool> onChanged;

  static const _title = 'This machine takes plates';

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    child: ZTap(
      label: _title,
      toggled: value,
      corner: ZSize.iconCorner,
      onTap: () => onChanged(!value),
      child: Container(
        constraints: const BoxConstraints(minHeight: ZSize.button),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: context.z.line)),
        ),
        child: Row(
          spacing: ZSize.gap,
          children: [
            const Expanded(child: Text(_title, style: ZText.body)),
            ExcludeFocus(
              child: ZSwitch(label: _title, value: value, onChanged: onChanged),
            ),
          ],
        ),
      ),
    ),
  );
}
