import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/profile.dart';
import '../domain/wording.dart';
import '../theme/zenith_tokens.dart';
import 'controls.dart';
import 'icons.dart';
import 'press.dart';
import 'surfaces.dart';
import 'training.dart';

// One number of a workout or of the body: how a cover card shows it, and the
// sheets that change it. Both keep a change only on "Save" (SH3).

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

/// A number with its word below, on a cover. With [onChange] it can be tapped.
class ZAmount extends StatelessWidget {
  const ZAmount(
    this.value,
    this.word, {
    required this.color,
    this.pencil = false,
    this.changeLabel,
    this.onChange,
    this.wordStrut,
    this.figures,
    this.minHeight = ZSize.button,
    super.key,
  });
  final String value;
  final String word;

  /// The text colour of the cover.
  final Color color;

  /// Shows the pencil beside the word.
  final bool pencil;

  /// What a screen reader says for the tap area.
  final String? changeLabel;
  final VoidCallback? onChange;

  /// Sets the height of the line of the word.
  final StrutStyle? wordStrut;

  /// For example tabular figures, for a number that counts up.
  final List<FontFeature>? figures;

  /// The least height of the tap area.
  final double minHeight;

  /// Numbers and units shrink before they wrap or are cut (TY4).
  Widget _whole(Widget child) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerLeft,
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    final amount = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _whole(
          Text(
            value,
            style: ZText.title.copyWith(color: color, fontFeatures: figures),
            textScaler: MediaQuery.textScalerOf(
              context,
            ).clamp(maxScaleFactor: 1.3),
          ),
        ),
        _whole(
          Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 5,
            children: [
              Text(
                word,
                style: ZText.small.copyWith(color: color),
                strutStyle: wordStrut,
              ),
              if (pencil) ZGlyph(ZIcon.edit, size: 16, color: color),
            ],
          ),
        ),
      ],
    );
    final change = onChange;
    if (change == null) return amount;
    return Align(
      alignment: Alignment.topLeft,
      // No wider than itself where the counters wrap.
      widthFactor: 1,
      heightFactor: 1,
      // A button of its own also in a card that is one node.
      child: Semantics(
        container: true,
        child: ZTap(
          label: changeLabel!,
          corner: ZSize.iconCorner,
          onDark: color.computeLuminance() > 0.5,
          onTap: change,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: minHeight,
              minWidth: ZSize.touch,
            ),
            child: amount,
          ),
        ),
      ),
    );
  }
}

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
  final rolling = ValueNotifier<double?>(null);
  return showZSheet<double>(
    context,
    title: amount.title,
    builder: (_) => ValueListenableBuilder(
      valueListenable: value,
      builder: (context, shown, _) => _AmountContent(
        amount: amount,
        value: shown,
        rolling: rolling,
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
    required this.rolling,
    required this.onChanged,
  });
  final _Amount amount;
  final double value;
  final ValueNotifier<double?> rolling;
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
        grid: StepGrid(amount.step),
        min: amount.min,
        max: amount.max,
        major: 10,
        format: amount.format,
        label: amount.ruler,
        onChanged: onChanged,
        rolling: rolling,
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
          RollingNumber(
            value: value,
            rolling: rolling,
            format: amount.value,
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
