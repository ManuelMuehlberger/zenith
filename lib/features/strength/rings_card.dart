import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/muscle.dart';
import '../../domain/strength_rings.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/charts.dart';
import '../../ui/controls.dart';
import '../../ui/press.dart';
import 'rings_help.dart';
import 'rings_words.dart';

/// The dark card of the strength page over 7 days: the gain and the growth
/// rings of eleven muscles. A tap on a muscle shows it alone.
class RingsCard extends StatefulWidget {
  const RingsCard({
    required this.rings,
    required this.muscle,
    required this.onMuscle,
    super.key,
  });
  final StrengthRings rings;

  /// The one that is shown alone.
  final Muscle? muscle;
  final ValueChanged<Muscle> onMuscle;

  @override
  State<RingsCard> createState() => _RingsCardState();
}

class _RingsCardState extends State<RingsCard>
    with SingleTickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  late final _grown = AnimationController(vsync: this);
  late RingScene _scene = RingScene.of(widget.rings);
  var _opened = false;

  /// Scrolled out of sight and back it does not open again.
  @override
  bool get wantKeepAlive => true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (ZMotion.calm(context)) {
      _grown.value = 1;
    } else if (!_opened) {
      _grown.duration = RingPainter.timeFor(_scene.rings.length);
      unawaited(_grown.forward());
    }
    _opened = true;
  }

  @override
  void didUpdateWidget(RingsCard old) {
    super.didUpdateWidget(old);
    if (old.rings != widget.rings) _scene = RingScene.of(widget.rings);
  }

  @override
  void dispose() {
    _grown.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return ClipRRect(
      borderRadius: const BorderRadius.all(Radius.circular(ZSize.cardCorner)),
      child: ColoredBox(
        color: context.art.rings.ground,
        child: DefaultTextStyle.merge(
          style: ZText.body.copyWith(color: RingPalette.name),
          child: Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [_head(context), _drawing()],
            ),
          ),
        ),
      ),
    );
  }

  Widget _head(BuildContext context) {
    final headline = ringHeadline(widget.rings, widget.muscle);
    final hasJump = widget.rings.muscles.any((m) => m.dot == RingDot.greatJump);
    return Stack(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 66, 6),
          child: MergeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 3,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    headline.value,
                    style: ZText.title.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                    textScaler: MediaQuery.textScalerOf(
                      context,
                    ).clamp(maxScaleFactor: 1.3),
                  ),
                ),
                Text(
                  headline.note,
                  style: ZText.small.copyWith(color: RingPalette.note),
                ),
              ],
            ),
          ),
        ),
        Positioned(
          top: 8,
          right: 6,
          child: ZInfoButton(
            label: ringsHelpLabel,
            onDark: true,
            onPressed: () => showRingsHelp(context, hasJump: hasJump),
          ),
        ),
      ],
    );
  }

  Widget _drawing() => LayoutBuilder(
    builder: (context, box) {
      final scale = box.maxWidth / RingScene.size.width;
      return SizedBox(
        height: RingScene.size.height * scale,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(child: _picture(context, scale)),
            for (final (at, muscle) in ringMuscles.indexed)
              _name(context, at, muscle, scale),
          ],
        ),
      );
    },
  );

  /// The names are the buttons for a screen reader, a finger can also tap the
  /// piece of a muscle.
  Widget _picture(BuildContext context, double scale) => GestureDetector(
    excludeFromSemantics: true,
    onTapUp: (tap) {
      final muscle = RingScene.muscleAt(tap.localPosition / scale);
      if (muscle != null) widget.onMuscle(muscle);
    },
    child: RepaintBoundary(
      child: CustomPaint(
        size: Size.infinite,
        painter: RingPainter(
          scene: _scene,
          view: Offset.zero & RingScene.size,
          colors: ringColorsOf(context),
          only: ringPlace(widget.muscle),
          grown: _grown,
        ),
      ),
    ),
  );

  Widget _name(BuildContext context, int at, Muscle muscle, double scale) {
    const width = 96.0;
    const inset = 8.0;
    final point = RingScene.pointAt(at, RingScene.names) * scale;
    // -1 starts at the point, 1 ends there, 0 is centred on it.
    final side = (point.dx - RingScene.centre.dx * scale).abs() < 14
        ? 0
        : point.dx > RingScene.centre.dx * scale
        ? -1
        : 1;
    final card = RingScene.size.width * scale;
    // On a narrow phone a name moves towards the rings, so that it keeps its
    // size.
    final room = math.max(66.0, 75 * scale);
    final (left, wide) = switch (side) {
      -1 => () {
        final left = math.min(point.dx - inset, card - room);
        return (left, math.min(width, card - left));
      }(),
      1 => () {
        final right = math.max(point.dx + inset, room);
        final wide = math.min(width, right);
        return (right - wide, wide);
      }(),
      _ => (point.dx - width / 2, width),
    };
    // At the top and the bottom a name stands a little further out.
    final shift = side != 0
        ? 0.0
        : point.dy < RingScene.centre.dy * scale
        ? -5.0
        : 4.0;
    final selected = widget.muscle == muscle;
    final trained = widget.rings.muscles
        .firstWhere((m) => m.muscle == muscle)
        .trained;
    return Positioned(
      left: left,
      top: point.dy + shift - ZSize.touch / 2,
      width: wide,
      height: ZSize.touch,
      child: ZTap(
        label: ringLabel(widget.rings, muscle),
        selected: selected,
        onTap: () => widget.onMuscle(muscle),
        corner: ZSize.touch / 2,
        onDark: true,
        child: Padding(
          padding: EdgeInsets.only(
            left: side < 0 ? inset : 2,
            right: side > 0 ? inset : 2,
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment(side.toDouble(), 0),
            child: Text(
              muscle.label,
              style: ZText.ringName.copyWith(
                fontVariations: [
                  FontVariation(
                    'wght',
                    selected
                        ? 800
                        : trained
                        ? 600
                        : 400,
                  ),
                ],
                color: trained ? RingPalette.name : RingPalette.nameUntrained,
              ),
              textScaler: MediaQuery.textScalerOf(
                context,
              ).clamp(maxScaleFactor: 1.3),
            ),
          ),
        ),
      ),
    );
  }
}
