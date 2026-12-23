import 'package:material_ui/material_ui.dart';

import '../../domain/insights.dart';
import '../../domain/muscle.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/charts.dart';
import '../../ui/press.dart';

/// One muscle: its sets and where they lie against the usual amount. The whole
/// row filters the page.
class MuscleRow extends StatelessWidget {
  const MuscleRow({
    required this.muscle,
    required this.sets,
    required this.max,
    required this.selected,
    required this.onTap,
    super.key,
  });
  final Muscle muscle;
  final VolumeAmount sets;

  /// The right end of the gauges, the same in every row.
  final double max;
  final bool selected;
  final VoidCallback onTap;

  String get _label {
    final said = '${muscle.label}, ${countText(sets.value, 'set')}';
    // Without a usual amount there is nothing to compare with.
    return sets.usual == null ? said : '$said. ${verdictText(sets.verdict)}';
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
          color: selected ? context.z.page : null,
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
                  numberText((sets.value * 2).round() / 2),
                  style: style.copyWith(
                    fontVariations: const [FontVariation('wght', 750)],
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            UsualGauge(value: sets.value, max: max, usual: sets.usual),
          ],
        ),
      ),
    );
  }
}
