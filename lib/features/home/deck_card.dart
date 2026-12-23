import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/cover.dart';
import '../../domain/profile.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/cover.dart';
import '../../ui/icons.dart';
import '../../ui/press.dart';
import '../../ui/surfaces.dart';
import '../../ui/training.dart';
import 'home_data.dart';

/// A workout to start or continue. A tap on the card opens it.
class DeckCard extends StatelessWidget {
  const DeckCard({
    required this.workout,
    required this.unit,
    required this.onOpen,
    required this.onStart,
    super.key,
  });
  final DeckWorkout workout;
  final WeightUnit unit;
  final VoidCallback onOpen;
  final VoidCallback onStart;

  static const double _side = 20;

  @override
  Widget build(BuildContext context) {
    final bar = workout.bar;
    return ZCard(
      surface: surfaceOf(workout.cover.color),
      padding: EdgeInsets.only(top: bar == null ? 18 : 16, bottom: 14),
      onTap: onOpen,
      semanticLabel: workout.name,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: _side),
            child: _head(context),
          ),
          const SizedBox(height: 10),
          if (bar != null) ...[
            BarbellView(
              kg: bar.kg,
              unit: unit,
              onAccent: workout.cover.color == CoverColor.orange,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(_side, 6, _side, 10),
              child: Text(
                bar.text,
                textAlign: TextAlign.center,
                style: ZText.smallStrong,
              ),
            ),
          ] else
            ..._list(),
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
  }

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

  List<Widget> _list() => [
    if (workout.exercises case final exercises?)
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: _side),
        child: Text(exercises, style: ZText.body),
      ),
    if (workout.counts case final counts?)
      Padding(
        padding: const EdgeInsets.fromLTRB(_side, 6, _side, 0),
        child: Text(counts, style: ZText.small),
      ),
    const SizedBox(height: 15),
  ];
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
