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
  Widget build(BuildContext context) {
    final style = ZText.smallStrong.copyWith(height: 1.2, color: context.z.ink);
    return ZTap(
      label: _label,
      selected: selected,
      onTap: onTap,
      corner: ZSize.fieldCorner,
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 3, 10, 2),
        decoration: BoxDecoration(
          color: selected ? context.z.fill : null,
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
                Text(muscle.label, style: style),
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
      ),
    );
  }
}
