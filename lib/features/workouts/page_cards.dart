import 'package:material_ui/material_ui.dart';

import '../../theme/zenith_tokens.dart';
import '../../ui/dashes.dart';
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
        foregroundPainter: dashed ? ZDashes(z.dashed) : null,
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
