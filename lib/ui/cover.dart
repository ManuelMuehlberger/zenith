import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../domain/cover.dart';
import '../theme/palettes.dart';
import '../theme/zenith_tokens.dart';
import 'cover/cover_painting.dart';
import 'cover/cover_photo.dart';

// policy: allow-public-api redesign contract
export 'cover/cover_build_animation.dart';
export 'cover/cover_photo.dart' show CoverFolder, CoverPhoto;

/// The picture of a workout. Without [corner] it is a quarter of [size], 24 at
/// most.
/// [visibleSets] hides the later sets while the cover is built up. An own
/// picture is uncovered from the bottom instead.
///
/// [ring] draws a hairline outside the cover, for dark and coloured surfaces.
/// In dark every cover has it.
/// From the size on the workout page on, a cover always has it and its shadow.
// policy: allow-public-api redesign contract
class WorkoutCover extends StatelessWidget {
  const WorkoutCover(
    this.spec, {
    required this.size,
    this.visibleSets,
    this.ring = false,
    this.corner,
    super.key,
  });
  final CoverSpec spec;
  final double size;
  final int? visibleSets;
  final bool ring;
  final double? corner;

  @override
  Widget build(BuildContext context) {
    final cover = PreparedCover.of(spec);
    final large = size >= ZSize.coverOnPlan;
    final ratio = MediaQuery.devicePixelRatioOf(context);
    final sets = cover.art.sets;
    final art = context.art;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: CoverPhotoBuilder(
          path: CoverFolder.pathOf(context, spec.image),
          pixels: (size * ratio).ceil(),
          builder: (context, photo, isMissing) => CustomPaint(
            painter: _CoverPainter(
              cover: cover,
              steps: cover.art.stepsFor(visibleSets),
              ground: isMissing
                  ? null
                  : art.covers.looks[spec.color.index].background,
              photo: photo,
              shown: visibleSets == null || sets == 0 ? 1 : visibleSets! / sets,
              pixelRatio: ratio,
              corner: corner ?? coverCorner(size),
              shadow: large ? art.shadows.largeCover.single : null,
              ring: large
                  ? CoverPalette.largeHairline
                  : ring || art.covers.alwaysRing
                  ? CoverPalette.hairline
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}

class _CoverPainter extends CustomPainter {
  _CoverPainter({
    required this.cover,
    required this.steps,
    required this.ground,
    required this.photo,
    required this.shown,
    required this.pixelRatio,
    required this.corner,
    required this.shadow,
    required this.ring,
  });
  final PreparedCover cover;
  final int steps;

  /// Set for a cover with an own picture: its ground while that is read. Null
  /// draws the style.
  final Color? ground;
  final ui.Image? photo;
  final double shown;
  final double pixelRatio;
  final double corner;
  final BoxShadow? shadow;
  final Color? ring;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    paintCoverEdge(canvas, rect, corner, shadow: shadow, ring: ring);
    if (ground case final ground?) {
      paintCoverSurface(
        canvas,
        rect,
        corner,
        background: ground,
        ghost: false,
        content: (canvas) {
          if (photo case final photo?) {
            paintCoverPhoto(canvas, photo, shown: shown);
          }
        },
      );
      return;
    }
    final pixels = (size.width * pixelRatio).ceil();
    final image = CoverImages.shared.of(
      cover,
      pixels: pixels,
      corner: corner * pixels / size.width,
      steps: steps,
    );
    canvas.drawImageRect(
      image,
      Offset.zero & Size.square(pixels.toDouble()),
      rect,
      Paint()..filterQuality = FilterQuality.low,
    );
  }

  @override
  bool shouldRepaint(_CoverPainter old) =>
      old.cover.key != cover.key ||
      old.steps != steps ||
      old.ground != ground ||
      old.photo != photo ||
      old.shown != shown ||
      old.pixelRatio != pixelRatio ||
      old.corner != corner ||
      old.shadow != shadow ||
      old.ring != ring;
}
