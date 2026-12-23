import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/profile.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/icons.dart';
import '../../ui/press.dart';
import '../../ui/training.dart';

/// The unit and the body weight, by ruler or buttons.
// policy: allow-public-api a step of the first start.
class WeightStep extends StatefulWidget {
  const WeightStep({
    required this.kg,
    required this.unit,
    required this.onKg,
    required this.onUnit,
    super.key,
  });
  final double kg;
  final WeightUnit unit;
  final ValueChanged<double> onKg;
  final ValueChanged<WeightUnit> onUnit;

  @override
  State<WeightStep> createState() => _WeightStepState();
}

class _WeightStepState extends State<WeightStep> {
  /// What passes the mark of the ruler while it rolls.
  final _rolling = ValueNotifier<double?>(null);

  double get kg => widget.kg;
  WeightUnit get unit => widget.unit;
  ValueChanged<double> get onKg => widget.onKg;
  ValueChanged<WeightUnit> get onUnit => widget.onUnit;

  @override
  void dispose() {
    _rolling.dispose();
    super.dispose();
  }

  bool get _pounds => unit == WeightUnit.lb;

  // The same steps and ends as everywhere else for the body weight.
  double get _step => _pounds ? 0.2 : 0.1;
  double get _min => _pounds ? 44 : 20;
  double get _max => _pounds ? 660 : 300;

  /// What is shown, in the chosen unit with one decimal.
  double get _shown => (weightIn(kg, unit) * 10).round() / 10;

  void _set(double shown) => onKg(shown / weightIn(1, unit));

  VoidCallback? _by(double step) {
    final next = ((_shown + step) * 10).round() / 10;
    if (next < _min || next > _max) return null;
    return () {
      unawaited(HapticFeedback.lightImpact());
      _set(next);
    };
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 22),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: ZSize.margin - 4),
        // Unbounded, so that the segments are only as wide as their labels.
        child: Align(
          alignment: Alignment.centerLeft,
          child: FittedBox(fit: BoxFit.scaleDown, child: _units(context)),
        ),
      ),
      const SizedBox(height: 34),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: ZSize.margin - 4),
        child: Row(
          spacing: 8,
          children: [
            _button(context, ZIcon.less, 'Less', _by(-_step)),
            Expanded(child: _number(context)),
            _button(context, ZIcon.add, 'More', _by(_step)),
          ],
        ),
      ),
      const SizedBox(height: 14),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: ZSize.margin - 4),
        child: ZRuler(
          value: _shown,
          grid: StepGrid(_step),
          min: _min,
          max: _max,
          major: 10,
          format: numberText,
          label: 'Body weight',
          onChanged: _set,
          rolling: _rolling,
        ),
      ),
    ],
  );

  Widget _units(BuildContext context) => Container(
    padding: const EdgeInsets.all(2),
    decoration: ShapeDecoration(
      color: context.z.card,
      shape: const StadiumBorder(),
    ),
    child: ZSegments<WeightUnit>(
      choices: const [
        ZChoice(WeightUnit.kg, 'kg'),
        ZChoice(WeightUnit.lb, 'lb'),
      ],
      selected: unit,
      onChanged: onUnit,
      onPage: true,
      hug: true,
      labelPadding: 24,
    ),
  );

  Widget _button(
    BuildContext context,
    ZIcon icon,
    String label,
    VoidCallback? onTap,
  ) => ZTap(
    label: label,
    value: '${bodyWeightText(kg, unit)} now',
    onTap: onTap,
    corner: 26,
    repeats: true,
    child: Container(
      width: 52,
      height: 52,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: context.z.card, shape: BoxShape.circle),
      child: ZGlyph(
        icon,
        size: 22,
        color: onTap == null ? context.z.dashed : context.z.ink,
      ),
    ),
  );

  Widget _number(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        spacing: 6,
        children: [
          RollingNumber(
            value: _shown,
            rolling: _rolling,
            format: (value) => value.toStringAsFixed(1),
            style: ZText.number.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          Text(unit.name, style: ZText.name),
        ],
      ),
    ),
  );
}
