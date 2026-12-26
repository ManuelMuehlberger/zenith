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

/// The weight of today: the number, the ruler and the button that saves it.
/// Once it is saved only the number stays, and the chart gets the room.
class EntryCard extends StatefulWidget {
  const EntryCard({
    required this.data,
    required this.turned,
    required this.open,
    required this.onOpen,
    required this.onSave,
    super.key,
  });
  final WeightData data;

  /// The chosen weight in kg, null while the ruler is untouched.
  final ValueNotifier<double?> turned;

  /// Whether the ruler is there although today has a weight.
  final bool open;
  final VoidCallback onOpen;
  final VoidCallback onSave;

  @override
  State<EntryCard> createState() => _EntryCardState();
}

class _EntryCardState extends State<EntryCard> {
  WeightData get data => widget.data;

  @override
  Widget build(BuildContext context) {
    final closed = data.todayValue != null && !widget.open;
    final content = closed ? _saved(context) : _ruler();
    return ZCard(
      surface: ZSurface.steel,
      padding: EdgeInsets.zero,
      child: ZMotion.calm(context)
          ? content
          : AnimatedSize(
              duration: ZMotion.zoom,
              curve: ZMotion.glide,
              alignment: Alignment.topCenter,
              child: AnimatedSwitcher(
                duration: ZMotion.waveMorph,
                // One is gone before the other comes.
                switchInCurve: const Interval(0.45, 1),
                switchOutCurve: const Interval(0.6, 1),
                // Only the new content gives the card its height.
                layoutBuilder: (current, old) => Stack(
                  alignment: Alignment.topCenter,
                  children: [
                    for (final child in old)
                      Positioned(top: 0, left: 0, right: 0, child: child),
                    ?current,
                  ],
                ),
                child: KeyedSubtree(key: ValueKey(closed), child: content),
              ),
            ),
    );
  }

  Widget _ruler() => Padding(
    padding: const EdgeInsets.only(top: 14, bottom: 18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Today', textAlign: TextAlign.center, style: ZText.label),
        const SizedBox(height: 8),
        WeightRuler(
          data: data,
          turned: widget.turned,
          startKg: data.startKg,
          label: 'Body weight',
        ),
        const SizedBox(height: 4),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: ZButton('Save for today', onPressed: widget.onSave),
        ),
      ],
    ),
  );

  Widget _saved(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(
      ZSize.cardPadding,
      16,
      ZSize.cardPadding,
      18,
    ),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 10,
      children: [
        Semantics(
          container: true,
          liveRegion: true,
          label: 'Saved for today, ${data.amount(data.todayValue!)}',
          excludeSemantics: true,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 6,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 6,
                children: [
                  const Text('Today', style: ZText.label),
                  ZGlyph(
                    ZIcon.check,
                    size: 18,
                    stroke: 2.6,
                    color: context.z.ink,
                  ),
                ],
              ),
              Text(
                data.amount(data.todayValue!),
                style: ZText.number.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
                textScaler: MediaQuery.textScalerOf(
                  context,
                ).clamp(maxScaleFactor: 1.3),
              ),
            ],
          ),
        ),
        ZSmallButton(
          'Change',
          kind: ZSmallKind.raised,
          onPressed: widget.onOpen,
        ),
      ],
    ),
  );
}

/// A weight between two buttons above a ruler. Turning rebuilds the number and
/// the ruler, the buttons only when they look different.
class WeightRuler extends StatefulWidget {
  const WeightRuler({
    required this.data,
    required this.turned,
    required this.startKg,
    required this.label,
    this.onWhite = false,
    super.key,
  });
  final WeightData data;

  /// The chosen weight in kg, null while the ruler is untouched.
  final ValueNotifier<double?> turned;

  /// Where an untouched ruler stands.
  final double startKg;
  final String label;

  /// In a sheet, where the round buttons need a fill of their own.
  final bool onWhite;

  @override
  State<WeightRuler> createState() => _WeightRulerState();
}

class _WeightRulerState extends State<WeightRuler> {
  /// What passes the mark of the ruler while it rolls.
  final _rolling = ValueNotifier<double?>(null);

  WeightData get data => widget.data;
  ValueNotifier<double?> get turned => widget.turned;

  @override
  void dispose() {
    _rolling.dispose();
    super.dispose();
  }

  double get _value => data.shown(turned.value ?? widget.startKg);

  void _turn(double value) => turned.value = data.kgOf(data.rounded(value));

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 16,
    children: [_number(), _ruler()],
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
      color: widget.onWhite
          ? context.z.page
          : context.z.card.withValues(alpha: 0.6),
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
      label: widget.label,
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
    required this.color,
    required this.onTap,
  });
  final ZIcon icon;
  final String label;
  final Color color;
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
        decoration: BoxDecoration(shape: BoxShape.circle, color: color),
        child: ZGlyph(icon, size: 22, color: onTap == null ? z.dashed : z.ink),
      ),
    );
  }
}
