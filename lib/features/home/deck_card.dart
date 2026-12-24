import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/cover.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/cover.dart';
import '../../ui/icons.dart';
import '../../ui/press.dart';
import '../../ui/surfaces.dart';
import 'home_data.dart';

/// A workout to start or continue. A tap on the card opens it.
class DeckCard extends StatelessWidget {
  const DeckCard({
    required this.workout,
    required this.onOpen,
    required this.onStart,
    super.key,
  });
  final DeckWorkout workout;
  final VoidCallback onOpen;
  final VoidCallback onStart;

  static const double _side = 20;

  @override
  Widget build(BuildContext context) => ZCard(
    surface: surfaceOf(workout.cover.color),
    padding: const EdgeInsets.only(top: 18, bottom: 14),
    onTap: onOpen,
    semanticLabel: workout.name,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(_side, 0, 18, 0),
          child: _head(context),
        ),
        const SizedBox(height: 12),
        for (final row in workout.rows) _Line(child: _exercise(context, row)),
        if (workout.footer case final footer?)
          _Line(
            child: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(footer, style: ZText.small),
            ),
          ),
        const SizedBox(height: 15),
        // Cards are as high as the highest, so the button stays at the end.
        const Spacer(),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: ZButton(
            workout.running ? 'Continue workout' : 'Start workout',
            // Ink on a night card needs the light edge.
            onColor: workout.cover.color == CoverColor.night,
            onPressed: onStart,
          ),
        ),
      ],
    ),
  );

  Widget _exercise(BuildContext context, CardRow row) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 36),
    child: Row(
      spacing: 10,
      children: [
        Expanded(
          child: Text(
            row.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: ZText.name,
          ),
        ),
        Text(row.amount, softWrap: false, style: ZText.small),
      ],
    ),
  );

  Widget _head(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // The card already has the name as its label.
            ExcludeSemantics(
              child: Text(
                workout.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: ZText.number.copyWith(height: ZText.title.height),
                textScaler: MediaQuery.textScalerOf(
                  context,
                ).clamp(maxScaleFactor: 1.3),
              ),
            ),
            if (workout.note case final note?)
              Padding(
                padding: const EdgeInsets.only(right: 14),
                child: Text(note, style: ZText.small),
              ),
          ],
        ),
      ),
      WorkoutCover(workout.cover, size: ZSize.coverOnHome, ring: true),
    ],
  );
}

/// A row below a thin line in the text colour of the card.
class _Line extends StatelessWidget {
  const _Line({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final color = DefaultTextStyle.of(context).style.color!;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: DeckCard._side),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: color.withValues(alpha: 0.2))),
      ),
      child: child,
    );
  }
}

/// The last card of the deck: a workout without a plan.
class EmptyWorkoutCard extends StatelessWidget {
  const EmptyWorkoutCard({required this.onTap, super.key});
  final VoidCallback onTap;

  static const double width = 160;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    return ZTap(
      label: 'Empty workout',
      onTap: onTap,
      corner: ZSize.cardCorner,
      child: CustomPaint(
        painter: _Dashes(z.dashed),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 10,
            children: [
              ZGlyph(ZIcon.add, size: 28, color: z.ink),
              Text(
                'Empty workout',
                textAlign: TextAlign.center,
                style: ZText.name.copyWith(color: z.ink),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The dashed outline of something not there yet (BT6), as on dashed buttons.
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
