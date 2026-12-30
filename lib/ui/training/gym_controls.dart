import 'package:material_ui/material_ui.dart';

import '../../domain/dumbbells.dart';
import '../../domain/profile.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../controls.dart';
import '../press.dart';

/// The width of the values of the steppers in rows of settings, so that their
/// buttons stand under each other.
const _valueWidth = 96.0;

/// How wide such a stepper is, for [ZSettingLine.beside].
const gymStepperWidth = 2 * ZSize.touch + _valueWidth;

/// The colours of the plates, side by side.
class PlateColourChoice extends StatelessWidget {
  const PlateColourChoice({
    required this.selected,
    required this.onChanged,
    super.key,
  });
  final PlateColours selected;
  final ValueChanged<PlateColours> onChanged;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 8,
    children: [
      for (final colours in PlateColours.values)
        Expanded(child: _choice(context, colours)),
    ],
  );

  Widget _choice(BuildContext context, PlateColours colours) {
    final z = context.z;
    final on = colours == selected;
    final label = switch (colours) {
      PlateColours.zenith => 'Zenith',
      PlateColours.competition => 'Competition',
      PlateColours.iron => 'Iron',
    };
    return ZTap(
      label: label,
      selected: on,
      corner: 22,
      onTap: () => onChanged(colours),
      child: Container(
        height: ZSize.touch,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        alignment: Alignment.center,
        decoration: ShapeDecoration(
          color: on ? z.selected : z.fill,
          shape: const StadiumBorder(),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            style: ZText.smallStrong.copyWith(color: on ? z.onSelected : z.ink),
          ),
        ),
      ),
    );
  }
}

/// The heaviest dumbbell of a gym, with minus and plus.
class HeaviestDumbbellStepper extends StatelessWidget {
  const HeaviestDumbbellStepper({
    required this.dumbbells,
    required this.unit,
    required this.onChanged,
    super.key,
  });
  final Dumbbells dumbbells;
  final WeightUnit unit;
  final ValueChanged<Dumbbells> onChanged;

  @override
  Widget build(BuildContext context) {
    final (least, most, step) = Dumbbells.boundsOf(unit);
    final heaviest = dumbbells.heaviest;
    void change(double next) =>
        onChanged(dumbbells.copyWith(heaviest: next.clamp(least, most)));
    return ZStepper(
      value: '${numberText(heaviest)} ${unit.name}',
      valueWidth: _valueWidth,
      lessLabel: 'Lower heaviest dumbbell',
      moreLabel: 'Higher heaviest dumbbell',
      onLess: heaviest <= least ? null : () => change(heaviest - step),
      onMore: heaviest >= most ? null : () => change(heaviest + step),
    );
  }
}

/// The rest between sets, with minus and plus. [size] is above 44 where it is
/// the only thing of a sheet.
class RestStepper extends StatelessWidget {
  const RestStepper({
    required this.seconds,
    required this.onChanged,
    this.size = ZSize.touch,
    super.key,
  });
  final int seconds;
  final ValueChanged<int> onChanged;
  final double size;

  @override
  Widget build(BuildContext context) {
    void change(int by) => onChanged((seconds + by).clamp(0, mostRestSeconds));
    return ZStepper(
      value: clockText(Duration(seconds: seconds)),
      size: size,
      valueWidth: size > ZSize.touch ? null : _valueWidth,
      lessLabel: 'Less rest',
      moreLabel: 'More rest',
      onLess: seconds > 0 ? () => change(-restStepSeconds) : null,
      onMore: seconds < mostRestSeconds ? () => change(restStepSeconds) : null,
    );
  }
}

/// The highest level of the cardio machines, with minus and plus.
class HighestLevelStepper extends StatelessWidget {
  const HighestLevelStepper({
    required this.level,
    required this.onChanged,
    super.key,
  });
  final int level;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    void change(int by) =>
        onChanged((level + by).clamp(leastHighestLevel, mostHighestLevel));
    return ZStepper(
      value: '$level',
      valueWidth: _valueWidth,
      lessLabel: 'Lower the highest level',
      moreLabel: 'Raise the highest level',
      onLess: level <= leastHighestLevel ? null : () => change(-1),
      onMore: level >= mostHighestLevel ? null : () => change(1),
    );
  }
}
