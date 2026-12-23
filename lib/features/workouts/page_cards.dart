import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/icons.dart';
import '../../ui/press.dart';
import '../../ui/surfaces.dart';
import 'workout_card.dart';

/// Stands in place of the stack while there is no workout, as on Home.
class FirstWorkoutCard extends StatelessWidget {
  const FirstWorkoutCard({
    required this.onCreate,
    required this.onReadyMade,
    super.key,
  });
  final VoidCallback onCreate;
  final VoidCallback onReadyMade;

  @override
  Widget build(BuildContext context) => ZCard(
    surface: ZSurface.orange,
    padding: const EdgeInsets.fromLTRB(14, 20, 14, 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Semantics(
            header: true,
            child: Text(
              'Create your first workout',
              style: ZText.title,
              textScaler: MediaQuery.textScalerOf(
                context,
              ).clamp(maxScaleFactor: 1.3),
            ),
          ),
        ),
        const SizedBox(height: 18),
        ZButton('Create workout', onPressed: onCreate),
        const SizedBox(height: 4),
        // Lower than a quiet ZButton, as drawn.
        ZTap(
          label: 'See ready-made workouts',
          onTap: onReadyMade,
          corner: 24,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: const Center(
              heightFactor: 1,
              child: Text(
                'See ready-made workouts',
                textAlign: TextAlign.center,
                style: ZText.name,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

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
    if (largeText(context)) {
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
  const _Dashes(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = color;
    final outline = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          const Radius.circular(ZSize.cardCorner),
        ).deflate(1),
      );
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
  bool shouldRepaint(_Dashes old) => color != old.color;
}
