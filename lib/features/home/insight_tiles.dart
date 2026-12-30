import 'package:material_ui/material_ui.dart';

import '../../domain/muscle.dart';
import '../../theme/palettes.dart';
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
import 'volume_figure.dart';

const _medalSize = 128.0;

/// As high as a medal and the room around it.
const _bodyHeight = _medalSize + 16;
const _ringSize = 112.0;

/// Volume of the last 7 days beside a medal, new or close. They stack from 130%
/// text on (TY7), and volume alone takes the full width.
class InsightTiles extends StatefulWidget {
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
  State<InsightTiles> createState() => _InsightTilesState();
}

class _InsightTilesState extends State<InsightTiles> {
  /// The body keeps its view when a medal tile comes or goes beside it.
  final _body = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final first = _VolumeTile(
      volume: widget.volume,
      shape: widget.shape,
      onTap: widget.onVolume,
      bodyKey: _body,
    );
    final award = widget.award;
    if (award == null) return first;
    final second = _AwardTile(award: award, onTap: widget.onAward);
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
    this.arrow,
    required this.onTap,
    required this.heading,
    required this.picture,
    required this.title,
    required this.subtitle,
    this.value,
    this.ground,
    this.wide = false,
  });
  final String label;
  final String? value;

  /// As the heading without one.
  final Color? arrow;
  final VoidCallback onTap;
  final String heading;
  final Widget picture;
  final String title;
  final String subtitle;

  /// The colour of a reached medal, white without one.
  final MedalGround? ground;

  /// The picture reaches from edge to edge and right up to the words.
  final bool wide;

  static Widget _inset(Widget child) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: child,
  );

  (Color, Color) _textColors(ZColors z) => switch (ground) {
    null => (z.ink, z.inkSoft),
    MedalGround.peach => (z.onPeach, z.onSteelSoft),
    MedalGround.steel => (z.ink, z.onSteelSoft),
    MedalGround.gold => (z.ink, z.onGoldSoft),
  };

  Widget _content(BuildContext context) {
    final (ink, soft) = _textColors(context.z);
    return Stack(
      fit: StackFit.passthrough,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(0, 14, 0, 16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: wide ? 0 : 8,
            children: [
              _inset(
                // Room for the arrow.
                Padding(
                  padding: const EdgeInsets.only(right: 20),
                  child: Text(heading, style: ZText.label.copyWith(color: ink)),
                ),
              ),
              wide ? picture : _inset(Center(child: picture)),
              _inset(_words(ink, soft)),
            ],
          ),
        ),
        Positioned(
          top: 16,
          right: 14,
          child: ZGlyph(ZIcon.next, size: 18, color: arrow ?? ink),
        ),
      ],
    );
  }

  Widget _words(Color ink, Color soft) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        title,
        // The name of an exercise or a medal is often longer than half a
        // screen, and with larger text than three lines of it.
        maxLines: 4,
        overflow: TextOverflow.ellipsis,
        style: ZText.label.copyWith(color: ink),
      ),
      Text(
        subtitle,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: ZText.small.copyWith(color: soft),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => ZTap(
    label: label,
    value: value,
    onTap: onTap,
    corner: ZSize.cardCorner,
    child: ground == null
        ? ZCard(padding: EdgeInsets.zero, child: _content(context))
        : DecoratedBox(
            decoration: medalGround(
              ground!,
              ZSize.cardCorner,
              tones: context.art.medals,
            ),
            child: _content(context),
          ),
  );
}

class _VolumeTile extends StatelessWidget {
  const _VolumeTile({
    required this.volume,
    required this.shape,
    required this.onTap,
    required this.bodyKey,
  });
  final HomeVolume volume;
  final FigureShape shape;
  final VoidCallback onTap;
  final Key bodyKey;

  @override
  Widget build(BuildContext context) => _Tile(
    label: volume.label,
    value: volume.muscleText,
    arrow: context.z.inkSoft,
    onTap: onTap,
    heading: 'Volume',
    wide: true,
    picture: SizedBox(
      height: _bodyHeight,
      child: VolumeFigure(
        key: bodyKey,
        view: volume.focus.view,
        shape: shape,
        tones: tonesFor(volume.byMuscle),
      ),
    ),
    title: volume.title,
    subtitle: volume.subtitle,
  );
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
