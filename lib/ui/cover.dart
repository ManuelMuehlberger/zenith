import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../domain/cover.dart';
import '../theme/palettes.dart';

// Shells from F2 with the final sizes and callbacks. C4 draws the covers.

/// Corner is a quarter of [size], 24 at most. [visibleSets] hides the later
/// sets while the cover is built up.
class WorkoutCover extends StatelessWidget {
  const WorkoutCover(
    this.spec, {
    required this.size,
    this.visibleSets,
    this.ring = false,
    super.key,
  });
  final CoverSpec spec;
  final double size;
  final int? visibleSets;
  final bool ring;

  @override
  Widget build(BuildContext context) {
    final colors = CoverPalette.covers[spec.color.index];
    final sets = spec.exercises.fold(0, (sum, e) => sum + e.sets);
    final share = sets == 0 ? 1.0 : (visibleSets ?? sets) / sets;
    final cover = Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: colors[0],
        borderRadius: BorderRadius.circular(math.min(size / 4, 24)),
      ),
      foregroundDecoration: ring
          ? BoxDecoration(
              border: Border.all(color: CoverPalette.hairline),
              borderRadius: BorderRadius.circular(math.min(size / 4, 24)),
            )
          : null,
      alignment: Alignment.center,
      child: Container(
        width: size / 2 * share.clamp(0, 1),
        height: size / 2 * share.clamp(0, 1),
        decoration: BoxDecoration(color: colors[1], shape: BoxShape.circle),
      ),
    );
    return ExcludeSemantics(
      child: spec.exercises.isEmpty
          ? Opacity(opacity: CoverPalette.ghostOpacity, child: cover)
          : cover,
    );
  }
}

/// The finish animation. Ends in [target], a tap skips it.
///
/// The shell shows the end state at once and reports done after one frame.
class CoverBuildAnimation extends StatefulWidget {
  const CoverBuildAnimation({
    required this.spec,
    required this.target,
    required this.onDone,
    super.key,
  });
  final CoverSpec spec;
  final Rect target;
  final VoidCallback onDone;

  @override
  State<CoverBuildAnimation> createState() => _CoverBuildAnimationState();
}

class _CoverBuildAnimationState extends State<CoverBuildAnimation> {
  var _done = false;

  void _finish() {
    if (_done || !mounted) return;
    _done = true;
    widget.onDone();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _finish());
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: _finish,
    child: Stack(
      children: [
        Positioned.fromRect(
          rect: widget.target,
          child: WorkoutCover(widget.spec, size: widget.target.width),
        ),
      ],
    ),
  );
}
