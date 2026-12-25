import 'package:material_ui/material_ui.dart';

import '../../domain/muscle.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/awards.dart';
import '../../ui/figure.dart';
import '../../ui/icons.dart';
import '../../ui/medals.dart';
import '../../ui/press.dart';
import '../../ui/surfaces.dart';
import '../../ui/text_scale.dart';
import 'equal_height.dart';
import 'home_data.dart';

const _figure = Size(48, 104);
const _medalSize = 128.0;
const _ringSize = 112.0;

/// Volume of the last 7 days beside a medal, new or close. They stack from 130%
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
    if (hasLargeText(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: ZSize.gap,
        children: [first, second],
      );
    }
    return EqualHeightRow(gap: ZSize.gap, children: [first, second]);
  }
}

/// A half-width card that is one button, with the arrow in its corner. Its
/// heading, picture and words spread over its height.
class _Tile extends StatelessWidget {
  const _Tile({
    required this.label,
    required this.arrowColor,
    required this.onTap,
    required this.heading,
    required this.picture,
    required this.title,
    required this.subtitle,
    this.value,
    this.ground,
  });
  final String label;
  final String? value;
  final Color arrowColor;
  final VoidCallback onTap;
  final String heading;
  final Widget picture;
  final String title;
  final String subtitle;

  /// The colour of a reached medal, white without one.
  final MedalGround? ground;

  Widget _content(BuildContext context) {
    final soft = ground == null ? context.z.inkSoft : context.z.onSteelSoft;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              // Room for the arrow.
              Padding(
                padding: const EdgeInsets.only(right: 20),
                child: Text(
                  heading,
                  style: ZText.label.copyWith(color: context.z.ink),
                ),
              ),
              Center(child: picture),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    // The name of an exercise is often longer than half a
                    // screen, and with larger text than two lines of it.
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: ZText.label.copyWith(color: context.z.ink),
                  ),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: ZText.small.copyWith(color: soft),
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
    );
  }

  @override
  Widget build(BuildContext context) => ZTap(
    label: label,
    value: value,
    onTap: onTap,
    corner: ZSize.cardCorner,
    child: ground == null
        ? ZCard(padding: EdgeInsets.zero, child: _content(context))
        : DecoratedBox(
            decoration: medalGround(ground!, ZSize.cardCorner),
            child: _content(context),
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
      label: 'Volume, $sets in the last 7 days',
      value: muscles,
      arrowColor: context.z.inkSoft,
      onTap: onTap,
      heading: 'Volume',
      picture: SizedBox.fromSize(
        size: _figure,
        child: BodyFigure(
          shape: shape,
          side: FigureSide.front,
          tones: tonesFor(volume.byMuscle),
          semanticLabel: muscles,
        ),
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
    final open = award.open;
    return _Tile(
      ground: award.look?.ground,
      label: award.label,
      arrowColor: context.z.ink,
      onTap: onTap,
      heading: award.heading,
      picture: open == null
          ? Medal(award.look!, size: _medalSize)
          // As high as a medal, so that all tiles are.
          : SizedBox.square(
              dimension: _medalSize,
              child: Center(
                child: OpenMedal(
                  value: open.value,
                  unit: open.unit == 'weeks in a row' ? 'weeks' : open.unit,
                  progress: open.progress,
                  stripes: open.stripes,
                  size: _ringSize,
                ),
              ),
            ),
      title: award.title,
      subtitle: award.subtitle,
    );
  }
}
