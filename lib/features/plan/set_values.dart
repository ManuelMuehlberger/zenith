import 'package:material_ui/material_ui.dart';

import '../../domain/dumbbells.dart';
import '../../domain/exercise.dart';
import '../../domain/profile.dart';
import '../../domain/weight_step.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/press.dart';
import '../../ui/training.dart';
import '../../ui/training/number_wheel.dart';

/// The weight and reps of an open set: the fields of the running workout. What
/// is not set here stands flat, without white ground and arrows.
// policy: allow-public-api an open set of the exercise sheet
class SetValues extends StatelessWidget {
  const SetValues({
    required this.kg,
    required this.reps,
    required this.equipment,
    required this.unit,
    required this.onWeight,
    required this.onReps,
    this.dumbbells,
    this.onKg,
    this.onCount,
    this.top,
    super.key,
  });
  final double kg;
  final int reps;

  /// The upper number of reps of one that climbs, shown with a flat field.
  final int? top;
  final Equipment equipment;
  final WeightUnit unit;
  final Dumbbells? dumbbells;

  /// Turned to another weight. Null where the weight is not set here.
  final ValueChanged<double>? onKg;

  /// Turned to other reps. Null where they are a range.
  final ValueChanged<int>? onCount;

  /// A tap on the weight field, and one on the reps, also a flat one.
  final VoidCallback onWeight;
  final VoidCallback onReps;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 8,
    children: [
      Expanded(flex: 115, child: _weight()),
      Expanded(flex: 100, child: _reps()),
    ],
  );

  Widget _weight() {
    final shown = shownWeight(kg, unit);
    final change = onKg;
    if (change == null) {
      return _Flat(
        loadText(shown, equipment),
        unit: unit.name,
        below: 'next time',
      );
    }
    return NumberField(
      value: shown,
      grid: weightGrid(equipment, unit, dumbbells: dumbbells),
      min: leastWeight(equipment, unit),
      max: heaviestShown,
      unit: unit.name,
      equipment: equipment,
      label: 'Weight',
      height: fieldHeight,
      onChanged: (value) => change(value / weightIn(1, unit)),
      onOpen: onWeight,
    );
  }

  Widget _reps() {
    final change = onCount;
    if (change == null) {
      return _Flat(repsText(reps, top), below: 'reps', onTap: onReps);
    }
    return NumberField(
      value: reps.toDouble(),
      grid: const StepGrid(1),
      min: 1,
      // As many as a plan can have.
      max: 50,
      unit: 'reps',
      label: 'Reps',
      height: fieldHeight,
      onChanged: (value) => change(value.round()),
      onOpen: onReps,
    );
  }
}

/// A value that is not turned here, with what it is [below] it. With [onTap]
/// it is a button.
class _Flat extends StatelessWidget {
  const _Flat(this.value, {required this.below, this.unit, this.onTap});
  final String value;
  final String? unit;
  final String below;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final label = [value, ?unit, below].join(' ');
    final content = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: fieldHeight),
      child: _written(context),
    );
    if (onTap == null) {
      return Semantics(
        container: true,
        label: label,
        excludeSemantics: true,
        child: content,
      );
    }
    return ZTap(
      label: label,
      corner: ZSize.trainingCorner,
      onTap: onTap,
      child: content,
    );
  }

  Widget _written(BuildContext context) {
    final soft = ZText.small.copyWith(color: context.z.inkSoft);
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);
    return Padding(
      padding: const EdgeInsets.only(left: 14, right: 12),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              spacing: 6,
              children: [
                Text(value, textScaler: scaler, style: numberStyle),
                if (unit case final unit?)
                  Text(unit, textScaler: scaler, style: soft),
              ],
            ),
          ),
          Text(below, textScaler: scaler, style: soft),
        ],
      ),
    );
  }
}
