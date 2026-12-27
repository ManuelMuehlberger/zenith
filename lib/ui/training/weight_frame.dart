import 'package:material_ui/material_ui.dart';

import '../../domain/dumbbells.dart';
import '../../domain/exercise.dart';
import '../../domain/profile.dart';
import '../../domain/weight_step.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../controls.dart';
import '../icons.dart';
import 'step_button.dart';

/// The weight in kg of [shown] in [unit], within what can be entered for
/// [equipment].
// policy: allow-public-api what a picker of either sheet hands on
double kgOfShown(double shown, Equipment equipment, WeightUnit unit) =>
    shown.clamp(leastWeight(equipment, unit), heaviestShown) /
    weightIn(1, unit);

/// A weight picker, which scrolls in the room there is, and below it minus,
/// "Done" and plus. It fills a sheet from side to side.
// policy: allow-public-api the workout sheet and the plan sheet
class ZWeightFrame extends StatelessWidget {
  const ZWeightFrame({
    required this.equipment,
    required this.kg,
    required this.unit,
    required this.onChanged,
    required this.onDone,
    required this.picker,
    this.dumbbells,
    this.onStep,
    super.key,
  });
  final Equipment equipment;
  final double kg;
  final WeightUnit unit;
  final Dumbbells? dumbbells;

  /// Minus or plus changed the weight, in kg.
  final ValueChanged<double> onChanged;

  /// Called before [onChanged] by minus and plus.
  final VoidCallback? onStep;
  final VoidCallback onDone;

  /// The picker of the equipment in the height there is.
  final Widget Function(double room) picker;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Flexible(
        child: LayoutBuilder(
          builder: (context, room) => SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: picker(room.maxHeight),
          ),
        ),
      ),
      const SizedBox(height: 16),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: ZSize.margin),
        child: _buttons(),
      ),
    ],
  );

  Widget _buttons() {
    final shown = shownWeight(kg, unit);
    final grid = weightGrid(equipment, unit, dumbbells: dumbbells);
    void step(int way) {
      onStep?.call();
      onChanged(kgOfShown(grid.next(shown, way), equipment, unit));
    }

    return Row(
      spacing: 8,
      children: [
        StepButton(
          icon: ZIcon.less,
          label: 'Less weight',
          size: ZSize.button,
          onStep: shown <= leastWeight(equipment, unit) ? null : () => step(-1),
        ),
        Expanded(
          child: ZButton('Done', kind: ZButtonKind.second, onPressed: onDone),
        ),
        StepButton(
          icon: ZIcon.add,
          label: 'More weight',
          size: ZSize.button,
          onStep: shown >= heaviestShown ? null : () => step(1),
        ),
      ],
    );
  }
}
