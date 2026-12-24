import 'package:material_ui/material_ui.dart';

import '../domain/cover.dart';
import '../theme/palettes.dart';
import '../theme/zenith_tokens.dart';
import 'cover/cover_painting.dart';

// policy: allow-public-api redesign contract
export 'cover/cover_build_animation.dart';

/// The picture of a workout. Without [corner] it is a quarter of [size], 24 at
/// most.
/// [visibleSets] hides the later sets while the cover is built up.
///
/// [ring] draws a hairline outside the cover, for dark and coloured surfaces.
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
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _CoverPainter(
            cover: cover,
            steps: cover.art.stepsFor(visibleSets),
            pixelRatio: MediaQuery.devicePixelRatioOf(context),
            corner: corner ?? coverCorner(size),
            shadow: large,
            ring: large
                ? CoverPalette.largeHairline
                : ring
                ? CoverPalette.hairline
                : null,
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
    required this.pixelRatio,
    required this.corner,
    required this.shadow,
    required this.ring,
  });
  final PreparedCover cover;
  final int steps;
  final double pixelRatio;
  final double corner;
  final bool shadow;
  final Color? ring;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    paintCoverEdge(canvas, rect, corner, shadow: shadow, ring: ring);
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
      old.pixelRatio != pixelRatio ||
      old.corner != corner ||
      old.shadow != shadow ||
      old.ring != ring;
}
