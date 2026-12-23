import 'package:material_ui/material_ui.dart';

import '../../domain/muscle.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/charts.dart';
import '../../ui/figure.dart';
import '../../ui/icons.dart';
import '../../ui/press.dart';
import '../../ui/surfaces.dart';
import 'equal_height.dart';
import 'first_disc.dart';
import 'home_data.dart';

const _figure = Size(48, 104);
const _medalSize = 100.0;

/// Volume of the last 7 days beside the newest award. They stack from 130%
/// text on (TY7), and volume alone takes the full width.
class InsightTiles extends StatelessWidget {
  const InsightTiles({
    required this.volume,
    required this.shape,
    required this.onVolume,
    required this.onAward,
    this.award,
    super.key,
  });
  final HomeVolume volume;
  final FigureShape shape;
  final HomeAward? award;
  final VoidCallback onVolume;
  final VoidCallback onAward;

  @override
  Widget build(BuildContext context) {
    final first = _VolumeTile(volume: volume, shape: shape, onTap: onVolume);
    final award = this.award;
    if (award == null) return first;
    final second = _AwardTile(award: award, onTap: onAward);
    if (MediaQuery.textScalerOf(context).scale(100) >= 130) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: ZSize.gap,
        children: [first, second],
      );
    }
    return EqualHeightRow(gap: ZSize.gap, children: [first, second]);
  }
}

/// A half-width card that is one button, with the arrow in its corner.
class _Tile extends StatelessWidget {
  const _Tile({
    required this.surface,
    required this.label,
    required this.arrowColor,
    required this.onTap,
    required this.top,
    required this.title,
    required this.subtitle,
    this.value,
  });
  final ZSurface surface;
  final String label;
  final String? value;
  final Color arrowColor;
  final VoidCallback onTap;
  final Widget top;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => ZTap(
    label: label,
    value: value,
    onTap: onTap,
    corner: ZSize.cardCorner,
    child: ZCard(
      surface: surface,
      padding: EdgeInsets.zero,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                top,
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: ZText.label),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: ZText.small,
                    ),
                  ],
                ),
              ],
            ),
          ),
          Positioned(
            top: 16,
            right: 14,
            child: ZGlyph(ZIcon.next, size: 18, color: arrowColor),
          ),
        ],
      ),
    ),
  );
}

class _VolumeTile extends StatelessWidget {
  const _VolumeTile({
    required this.volume,
    required this.shape,
    required this.onTap,
  });
  final HomeVolume volume;
  final FigureShape shape;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final sets = countText(volume.sets, 'set');
    final muscles = volume.muscleText;
    return _Tile(
      surface: ZSurface.white,
      label: 'Volume, $sets in the last 7 days',
      value: muscles,
      arrowColor: context.z.inkSoft,
      onTap: onTap,
      top: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          const Text('Volume', style: ZText.label),
          Center(
            child: SizedBox.fromSize(
              size: _figure,
              child: BodyFigure(
                shape: shape,
                side: FigureSide.front,
                tones: tonesFor(volume.byMuscle),
                semanticLabel: muscles,
              ),
            ),
          ),
        ],
      ),
      title: sets,
      subtitle: 'last 7 days',
    );
  }
}

class _AwardTile extends StatelessWidget {
  const _AwardTile({required this.award, required this.onTap});
  final HomeAward award;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // As high as the title and figure of the tile beside it.
    final height =
        MediaQuery.textScalerOf(context).scale(ZText.label.fontSize!) *
            ZText.label.height! +
        8 +
        _figure.height;
    return _Tile(
      surface: ZSurface.steel,
      label: award.label,
      arrowColor: context.z.onPeachSoft,
      onTap: onTap,
      top: SizedBox(
        height: height,
        child: Align(
          alignment: Alignment.topCenter,
          child: Padding(
            // The smaller first medal hangs lower, in the middle of the space.
            padding: EdgeInsets.only(top: award.first ? 20 : 10),
            child: award.first
                ? const FirstDisc(size: 96)
                : Medal(
                    value: award.value,
                    unit: award.unit,
                    kind: switch (award.kind) {
                      AwardKind.record => MedalKind.record,
                      AwardKind.weeks => MedalKind.weeks,
                      AwardKind.workouts => MedalKind.workouts,
                    },
                    size: _medalSize,
                    // Long numbers are drawn smaller.
                    valueSize: award.value.length > 3 ? 28 : 36,
                  ),
          ),
        ),
      ),
      title: award.title,
      subtitle: award.subtitle,
    );
  }
}
