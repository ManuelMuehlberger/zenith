import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/icons.dart';
import '../../ui/press.dart';
import '../../ui/surfaces.dart';
import '../../ui/training.dart';
import 'weight_data.dart';

/// The number, the ruler and the button that saves it for today. Turning
/// rebuilds the number and the ruler, the rest only when it looks different.
class EntryCard extends StatefulWidget {
  const EntryCard({
    required this.data,
    required this.turned,
    required this.onSave,
    super.key,
  });
  final WeightData data;

  /// The chosen weight in kg, null while the ruler is untouched.
  final ValueNotifier<double?> turned;
  final VoidCallback onSave;

  @override
  State<EntryCard> createState() => _EntryCardState();
}

class _EntryCardState extends State<EntryCard> {
  /// What passes the mark of the ruler while it rolls.
  final _rolling = ValueNotifier<double?>(null);

  WeightData get data => widget.data;
  ValueNotifier<double?> get turned => widget.turned;
  VoidCallback get onSave => widget.onSave;

  @override
  void dispose() {
    _rolling.dispose();
    super.dispose();
  }

  double get _value => data.shown(turned.value ?? data.startKg);

  void _turn(double value) => turned.value = data.kgOf(data.rounded(value));

  @override
  Widget build(BuildContext context) => ZCard(
    surface: ZSurface.steel,
    padding: const EdgeInsets.only(top: 22, bottom: 18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _number(),
        const SizedBox(height: 16),
        _ruler(),
        const SizedBox(height: 4),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: _OnChange(
            listenable: turned,
            select: () => data.todayValue == _value,
            builder: (context, saved) => saved
                ? const _Saved()
                : ZButton('Save for today', onPressed: onSave),
          ),
        ),
      ],
    ),
  );

  Widget _number() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Row(
      spacing: 8,
      children: [
        _stepButton(-1),
        Expanded(
          child: ValueListenableBuilder(
            valueListenable: turned,
            builder: (context, _, _) => FittedBox(
              fit: BoxFit.scaleDown,
              child: RollingNumber(
                value: _value,
                rolling: _rolling,
                format: data.amount,
                style: ZText.number.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
                textScaler: MediaQuery.textScalerOf(
                  context,
                ).clamp(maxScaleFactor: 1.3),
              ),
            ),
          ),
        ),
        _stepButton(1),
      ],
    ),
  );

  Widget _stepButton(int direction) => _OnChange(
    listenable: turned,
    select: () => direction < 0 ? _value > data.min : _value < data.max,
    builder: (context, enabled) => _StepButton(
      icon: direction < 0 ? ZIcon.less : ZIcon.add,
      label:
          '${numberText(data.step)} ${data.unit.name} '
          '${direction < 0 ? 'less' : 'more'}',
      onTap: enabled ? () => _turn(_value + direction * data.step) : null,
    ),
  );

  Widget _ruler() => ValueListenableBuilder(
    valueListenable: turned,
    builder: (context, _, _) => ZRuler(
      value: _value,
      grid: StepGrid(data.step),
      min: data.min,
      max: data.max,
      major: 10,
      format: numberText,
      label: 'Body weight',
      earlier: data.earlier,
      large: true,
      onChanged: _turn,
      rolling: _rolling,
    ),
  );
}

/// Rebuilds only when [select] gives something else than before.
class _OnChange extends StatefulWidget {
  const _OnChange({
    required this.listenable,
    required this.select,
    required this.builder,
  });
  final Listenable listenable;
  final bool Function() select;
  final Widget Function(BuildContext, bool) builder;

  @override
  State<_OnChange> createState() => _OnChangeState();
}

class _OnChangeState extends State<_OnChange> {
  late bool _shown;

  void _look() {
    if (widget.select() != _shown) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    widget.listenable.addListener(_look);
  }

  @override
  void dispose() {
    widget.listenable.removeListener(_look);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, _shown = widget.select());
}

/// The half see-through circle beside the number, which `ZIconButton` has no
/// fill for.
class _StepButton extends StatelessWidget {
  const _StepButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final ZIcon icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    final onTap = this.onTap;
    return ZTap(
      label: label,
      repeats: true,
      corner: ZSize.headerButton / 2,
      onTap: onTap == null
          ? null
          : () {
              unawaited(HapticFeedback.lightImpact());
              onTap();
            },
      child: Container(
        width: ZSize.headerButton,
        height: ZSize.headerButton,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: z.card.withValues(alpha: 0.6),
        ),
        child: ZGlyph(icon, size: 22, color: onTap == null ? z.dashed : z.ink),
      ),
    );
  }
}

/// Stands where the button was, while today has exactly this weight.
class _Saved extends StatelessWidget {
  const _Saved();

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    liveRegion: true,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: ZSize.button),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 8,
        children: [
          ZGlyph(ZIcon.check, size: 20, stroke: 2.6, color: context.z.ink),
          const Flexible(child: Text('Saved for today', style: ZText.label)),
        ],
      ),
    ),
  );
}
