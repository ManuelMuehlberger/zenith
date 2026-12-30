import 'package:material_ui/material_ui.dart';

import '../../domain/insights.dart';
import '../../domain/muscle.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/charts.dart';
import '../../ui/press.dart';
import 'muscle_strip.dart';

/// One muscle: its reps and where they lie against the usual amount, or how
/// they went over time. The whole row filters the page.
class MuscleRow extends StatelessWidget {
  const MuscleRow({
    required this.muscle,
    required this.reps,
    required this.max,
    required this.selected,
    required this.onTap,
    this.strip,
    super.key,
  });
  final Muscle muscle;
  final VolumeAmount reps;

  /// The right end of the gauges, the same in every row.
  final double max;
  final bool selected;
  final VoidCallback onTap;

  /// Shown instead of the gauge, over six months and longer.
  final MuscleStrip? strip;

  String get _label {
    final weeks = strip == null ? '' : ', ${strip!.spoken}';
    final said = '${muscle.label}, ${repsCountText(reps.value)}$weeks';
    // Without a usual amount there is nothing to compare with.
    return reps.usual == null ? said : '$said. ${verdictText(reps.verdict)}';
  }

  @override
  Widget build(BuildContext context) => ZTap(
    label: _label,
    selected: selected,
    onTap: onTap,
    corner: ZSize.fieldCorner,
    child: _Field(
      color: selected ? context.z.fill : null,
      padding: const EdgeInsets.fromLTRB(10, 3, 10, 2),
      name: muscle.label,
      nameStyle: ZText.smallStrong,
      reps: reps,
      max: max,
      strip: strip,
    ),
  );
}

/// One part of a muscle, below its row. Without [onTap] it only tells its
/// amount, as for the exercises that have no part.
class PartRow extends StatelessWidget {
  const PartRow({
    required this.name,
    required this.spoken,
    required this.muscle,
    required this.reps,
    required this.max,
    this.selected = false,
    this.onTap,
    this.strip,
    super.key,
  });
  final String name;

  /// The full name, said instead of [name].
  final String spoken;
  final Muscle muscle;
  final VolumeAmount reps;
  final double max;
  final bool selected;
  final VoidCallback? onTap;
  final MuscleStrip? strip;

  String get _label => [
    spoken,
    repsCountText(reps.value),
    ?strip?.spoken,
    if (reps.usual != null) verdictText(reps.verdict).toLowerCase(),
    'part of ${muscle.label.toLowerCase()}',
  ].join(', ');

  @override
  Widget build(BuildContext context) {
    final field = _Field(
      color: selected ? context.z.card : null,
      padding: const EdgeInsets.fromLTRB(12, 4, 6, 4),
      name: name,
      nameStyle: ZText.smallStrong,
      reps: reps,
      max: max,
      strip: strip,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: onTap == null
          ? Semantics(
              container: true,
              label: _label,
              excludeSemantics: true,
              child: field,
            )
          : ZTap(
              label: _label,
              selected: selected,
              onTap: onTap,
              corner: ZSize.fieldCorner,
              child: field,
            ),
    );
  }
}

/// The name and the reps above the gauge or the strip.
class _Field extends StatelessWidget {
  const _Field({
    required this.color,
    required this.padding,
    required this.name,
    required this.nameStyle,
    required this.reps,
    required this.max,
    required this.strip,
  });
  final Color? color;
  final EdgeInsets padding;
  final String name;
  final TextStyle nameStyle;
  final VolumeAmount reps;
  final double max;
  final MuscleStrip? strip;

  @override
  Widget build(BuildContext context) {
    final style = nameStyle.copyWith(height: 1.2, color: context.z.ink);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color,
        borderRadius: const BorderRadius.all(
          Radius.circular(ZSize.fieldCorner),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 5,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 8,
            children: [
              Text(name, style: style),
              Text(
                numberText(reps.value.round()),
                style: style.copyWith(
                  fontVariations: const [FontVariation('wght', 750)],
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          strip ?? UsualGauge(value: reps.value, max: max, usual: reps.usual),
        ],
      ),
    );
  }
}
