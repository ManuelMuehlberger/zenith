import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/cover.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/controls.dart';
import '../../ui/cover.dart';
import '../../ui/icons.dart';
import '../../ui/press.dart';
import '../../ui/surfaces.dart';
import '../../ui/text_scale.dart';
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
    workout: workout.cover.color,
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
        const SizedBox(height: 21),
        // Cards are as high as the highest, so the button stays at the end.
        const Spacer(),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: ZButton(
            workout.running ? 'Continue workout' : 'Start workout',
            // Ink on a night card needs the light edge.
            onColor: workout.cover.color == CoverColor.night,
            onOrange: workout.cover.color == CoverColor.orange,
            onPressed: onStart,
          ),
        ),
      ],
    ),
  );

  Widget _exercise(BuildContext context, CardRow row) {
    final name = Text(
      row.name,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: ZText.name,
    );
    // From 130% text on, beside each other leaves too little of the name (TY7).
    final below = hasLargeText(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 36),
      child: below
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  name,
                  Text(row.amount, style: ZText.small),
                ],
              ),
            )
          : Row(
              spacing: 10,
              children: [
                Expanded(child: name),
                Text(row.amount, softWrap: false, style: ZText.small),
              ],
            ),
    );
  }

  Widget _head(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 10,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // The card already has the name as its label.
            ExcludeSemantics(
              child: _WholeWords(
                child: Text(
                  workout.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: ZText.title,
                  textScaler: MediaQuery.textScalerOf(
                    context,
                  ).clamp(maxScaleFactor: 1.3),
                ),
              ),
            ),
            if (workout.note case final note?) Text(note, style: ZText.small),
          ],
        ),
      ),
      WorkoutCover(workout.cover, size: ZSize.coverOnHome, ring: true),
    ],
  );
}

/// Draws a text smaller when its longest word is wider than the room, so that
/// no word breaks. A LayoutBuilder cannot do it below the deck's
/// IntrinsicHeight.
class _WholeWords extends SingleChildRenderObjectWidget {
  const _WholeWords({required Widget super.child});

  @override
  RenderBox createRenderObject(BuildContext context) => _RenderWholeWords();
}

class _RenderWholeWords extends RenderProxyBox {
  /// How much wider than the room the text is laid out, 1 or more.
  double _excess(double width) =>
      math.max(1, child!.getMinIntrinsicWidth(double.infinity) / width);

  @override
  double computeMinIntrinsicHeight(double width) =>
      computeMaxIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) {
    final excess = _excess(width);
    return child!.getMaxIntrinsicHeight(width * excess) / excess;
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final excess = _excess(constraints.maxWidth);
    final size = child!.getDryLayout(
      BoxConstraints(maxWidth: constraints.maxWidth * excess),
    );
    return constraints.constrain(size / excess);
  }

  @override
  void performLayout() {
    final excess = _excess(constraints.maxWidth);
    child!.layout(
      BoxConstraints(maxWidth: constraints.maxWidth * excess),
      parentUsesSize: true,
    );
    size = constraints.constrain(child!.size / excess);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final scale = 1 / _excess(constraints.maxWidth);
    transform.scaleByDouble(scale, scale, 1, 1);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final transform = Matrix4.identity();
    applyPaintTransform(child!, transform);
    layer = context.pushTransform(
      needsCompositing,
      offset,
      transform,
      super.paint,
      oldLayer: layer as TransformLayer?,
    );
  }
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
