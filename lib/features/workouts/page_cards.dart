import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../theme/zenith_tokens.dart';
import '../../ui/icons.dart';
import '../../ui/press.dart';
import '../../ui/text_scale.dart';

/// "Empty workout" and "Exercises", side by side.
class BottomTiles extends StatelessWidget {
  const BottomTiles({
    required this.onEmpty,
    required this.onExercises,
    super.key,
  });
  final VoidCallback onEmpty;
  final VoidCallback onExercises;

  @override
  Widget build(BuildContext context) {
    final empty = _Tile(
      'Empty workout',
      icon: const ZGlyph(ZIcon.add, size: 22, stroke: 2.4),
      dashed: true,
      onTap: onEmpty,
    );
    final exercises = _Tile(
      'Exercises',
      icon: const ZGlyph(ZIcon.workouts, size: 22, stroke: 2.2),
      onTap: onExercises,
    );
    if (hasLargeText(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: ZSize.gap,
        children: [empty, exercises],
      );
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: ZSize.gap,
        children: [
          Expanded(child: empty),
          Expanded(child: exercises),
        ],
      ),
    );
  }
}

/// Where a workout is let go to make a folder for it. 64 high.
class NewFolderSpot extends StatelessWidget {
  const NewFolderSpot({required this.aimed, super.key});

  /// What is carried would go here.
  final bool aimed;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: ZMotion.calm(context) ? Duration.zero : ZMotion.sheet,
      builder: (context, shown, child) => Opacity(opacity: shown, child: child),
      child: ExcludeSemantics(
        child: CustomPaint(
          foregroundPainter: _Dashes(aimed ? z.accent : z.dashed, whole: aimed),
          child: Container(
            constraints: const BoxConstraints(minHeight: 64),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            decoration: BoxDecoration(
              color: aimed ? z.card : null,
              borderRadius: const BorderRadius.all(
                Radius.circular(ZSize.cardCorner),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: ZSize.gap,
              children: [
                ZGlyph(ZIcon.add, size: 22, stroke: 2.4, color: z.ink),
                Flexible(
                  child: Text(
                    'New folder',
                    style: ZText.name.copyWith(color: z.ink),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 92 high, white or with a dashed outline.
class _Tile extends StatelessWidget {
  const _Tile(
    this.label, {
    required this.icon,
    required this.onTap,
    this.dashed = false,
  });
  final String label;
  final Widget icon;
  final VoidCallback onTap;
  final bool dashed;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    return ZTap(
      label: label,
      onTap: onTap,
      corner: ZSize.cardCorner,
      child: CustomPaint(
        foregroundPainter: dashed ? _Dashes(z.dashed) : null,
        child: Container(
          constraints: const BoxConstraints(minHeight: 92),
          padding: EdgeInsets.symmetric(
            // The outline takes 2 of the room inside, as it is drawn.
            horizontal: ZSize.tilePadding + (dashed ? 2 : 0),
            vertical: 12,
          ),
          decoration: BoxDecoration(
            color: dashed ? null : z.card,
            borderRadius: const BorderRadius.all(
              Radius.circular(ZSize.cardCorner),
            ),
          ),
          child: DefaultTextStyle.merge(
            style: ZText.name.copyWith(color: z.ink),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 6,
              children: [icon, Text(label)],
            ),
          ),
        ),
      ),
    );
  }
}

/// The dashed outline of BT6 around a tile: 2 wide, dashes of 4 with gaps of 2.
class _Dashes extends CustomPainter {
  const _Dashes(this.color, {this.whole = false});
  final Color color;

  /// 3 wide and without gaps.
  final bool whole;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = whole ? 3 : 2
      ..color = color;
    final edge = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(ZSize.cardCorner),
    ).deflate(paint.strokeWidth / 2);
    if (whole) return canvas.drawRRect(edge, paint);
    final outline = Path()..addRRect(edge);
    for (final line in outline.computeMetrics()) {
      for (var at = 0.0; at < line.length; at += 6) {
        canvas.drawPath(
          line.extractPath(at, math.min(at + 4, line.length)),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_Dashes old) => color != old.color || whole != old.whole;
}
