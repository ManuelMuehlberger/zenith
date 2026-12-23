import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/profile.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/icons.dart';
import '../../ui/press.dart';
import '../../ui/surfaces.dart';
import '../../ui/training.dart';

// The two sheets of the finish page about one number. Both keep a change only
// on "Save" (SH3).

const _stepSize = 52.0;
const _mostMinutes = 300.0;
const _lightestKg = 20.0;
const _heaviestKg = 300.0;

typedef _Amount = ({
  String title,
  String unit,
  String ruler,
  double step,
  double min,
  double max,
  String Function(double) format,
  String Function(double) value,
});

/// The minutes of the workout, 1 to 300. Null when closed without "Save".
Future<int?> showWorkoutTimeSheet(BuildContext context, int minutes) async {
  final saved = await _showAmountSheet(context, minutes.toDouble(), (
    title: 'Workout time',
    unit: 'min',
    ruler: 'Workout time in minutes',
    step: 1,
    min: 1,
    max: _mostMinutes,
    format: numberText,
    value: numberText,
  ));
  return saved?.round();
}

/// The body weight in kg. Null when closed without "Save".
Future<double?> showBodyWeightSheet(
  BuildContext context, {
  required double kg,
  required WeightUnit unit,
}) async {
  double rounded(double value) => (value * 10).round() / 10;
  final start = rounded(weightIn(kg, unit));
  final saved = await _showAmountSheet(context, start, (
    title: 'Body weight',
    unit: unit.name,
    ruler: 'Body weight',
    step: unit == WeightUnit.lb ? 0.2 : 0.1,
    min: weightIn(_lightestKg, unit).floorToDouble(),
    max: weightIn(_heaviestKg, unit).floorToDouble(),
    format: numberText,
    value: (value) => value.toStringAsFixed(1),
  ));
  if (saved == null) return null;
  // An untouched value is not converted back (UN1).
  return rounded(saved) == start ? kg : rounded(saved) / weightIn(1, unit);
}

Future<double?> _showAmountSheet(
  BuildContext context,
  double start,
  _Amount amount,
) {
  final value = ValueNotifier(start.clamp(amount.min, amount.max));
  return showZSheet<double>(
    context,
    title: amount.title,
    builder: (_) => ValueListenableBuilder(
      valueListenable: value,
      builder: (context, shown, _) => _AmountContent(
        amount: amount,
        value: shown,
        onChanged: (next) => value.value = double.parse(
          next.clamp(amount.min, amount.max).toStringAsFixed(1),
        ),
      ),
    ),
    bottom: (sheet) =>
        ZButton('Save', onPressed: () => Navigator.of(sheet).pop(value.value)),
  );
}

class _AmountContent extends StatelessWidget {
  const _AmountContent({
    required this.amount,
    required this.value,
    required this.onChanged,
  });
  final _Amount amount;
  final double value;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          _Step(
            icon: ZIcon.less,
            label: 'Less',
            onStep: value <= amount.min
                ? null
                : () => onChanged(value - amount.step),
          ),
          Expanded(child: _number(context)),
          _Step(
            icon: ZIcon.add,
            label: 'More',
            onStep: value >= amount.max
                ? null
                : () => onChanged(value + amount.step),
          ),
        ],
      ),
      const SizedBox(height: 14),
      ZRuler(
        value: value,
        step: amount.step,
        min: amount.min,
        max: amount.max,
        major: 10,
        format: amount.format,
        label: amount.ruler,
        onChanged: onChanged,
      ),
      const SizedBox(height: 18),
    ],
  );

  Widget _number(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Semantics(
      liveRegion: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        spacing: 6,
        children: [
          Text(
            amount.value(value),
            textScaler: MediaQuery.textScalerOf(
              context,
            ).clamp(maxScaleFactor: 1.3),
            style: ZText.number.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          Text(amount.unit, style: ZText.name),
        ],
      ),
    ),
  );
}

/// Minus or plus. Holding repeats (CH5).
class _Step extends StatelessWidget {
  const _Step({required this.icon, required this.label, required this.onStep});
  final ZIcon icon;
  final String label;

  /// Null at the end of the range.
  final VoidCallback? onStep;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    final step = onStep;
    return ZTap(
      label: label,
      repeats: true,
      corner: _stepSize / 2,
      onTap: step == null
          ? null
          : () {
              unawaited(HapticFeedback.lightImpact());
              step();
            },
      child: Container(
        width: _stepSize,
        height: _stepSize,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: step == null ? z.line : z.page,
        ),
        child: ZGlyph(icon, size: 22, color: step == null ? z.dashed : z.ink),
      ),
    );
  }
}
