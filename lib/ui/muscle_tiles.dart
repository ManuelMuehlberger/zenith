import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../domain/muscle.dart';
import '../theme/palettes.dart';
import '../theme/zenith_tokens.dart';
import 'figure.dart';
import 'figure/geometry.dart';
import 'press.dart';

/// What the cards of a muscle show of the figure, in its view box. The same
/// for all parts of a muscle, so that they compare.
const _crops = {
  Muscle.chest: Rect.fromLTWH(-58, 62, 116, 90),
  Muscle.back: Rect.fromLTWH(-60, 62, 120, 93),
  Muscle.shoulders: Rect.fromLTWH(-66, 52, 132, 102),
  Muscle.core: Rect.fromLTWH(-58, 112, 116, 90),
};

/// The side of the figure on which [part] is seen.
// policy: allow-public-api tested for every part of both bodies.
FigureSide sideOfPart(MusclePart part) =>
    part.muscle == Muscle.back || part == MusclePart.rearShoulders
    ? FigureSide.back
    : FigureSide.front;

/// A card for each part of a split [muscle], side by side: a close view of the
/// body with only that part in colour, and its name. Where a name does not fit
/// its share of the width, the row scrolls sideways.
// policy: allow-public-api part of the shared figure.
class ZMuscleTiles extends StatelessWidget {
  const ZMuscleTiles({
    required this.muscle,
    required this.shape,
    required this.chosen,
    required this.onTap,
    super.key,
  });
  final Muscle muscle;
  final FigureShape shape;
  final MusclePart? chosen;
  final ValueChanged<MusclePart> onTap;

  static const _gap = 8.0;

  /// Beside the name, inside a card.
  static const _side = 3.0;

  /// The width of the longest word, which must not break.
  double _wordWidth(BuildContext context) {
    final text = TextPainter(
      text: TextSpan(
        text: [
          for (final part in MusclePart.of(muscle)) ...part.label.split(' '),
        ].join('\n'),
        style: DefaultTextStyle.of(context).style.merge(ZText.smallStrong),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = text.width;
    text.dispose();
    return width.ceilToDouble();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final parts = MusclePart.of(muscle);
      final share =
          (constraints.maxWidth -
              2 * ZSize.margin -
              _gap * (parts.length - 1)) /
          parts.length;
      final width = math.max(share, _wordWidth(context) + 2 * _side);
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: ZSize.margin),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: _gap,
            children: [
              for (final part in parts)
                SizedBox(
                  key: ValueKey(part),
                  width: width,
                  child: _tile(context, part),
                ),
            ],
          ),
        ),
      );
    },
  );

  Widget _tile(BuildContext context, MusclePart part) {
    final z = context.z;
    final on = part == chosen;
    return ZTap(
      label: part.label,
      value: on ? 'chosen' : null,
      onTap: () => onTap(part),
      corner: ZSize.cardCorner - 6,
      child: AnimatedContainer(
        duration: ZMotion.calm(context) ? Duration.zero : ZMotion.press,
        constraints: const BoxConstraints(minHeight: 122),
        padding: const EdgeInsets.fromLTRB(_side, 8, _side, 8),
        decoration: BoxDecoration(
          color: on ? z.peach : z.card,
          borderRadius: BorderRadius.circular(ZSize.cardCorner - 6),
        ),
        child: Column(
          children: [
            SizedBox(
              width: double.infinity,
              height: 60,
              child: CustomPaint(
                painter: _ClosePainter(shape, part, context.art.figure),
              ),
            ),
            Expanded(
              child: Center(
                child: Text(
                  part.label,
                  textAlign: TextAlign.center,
                  style: ZText.smallStrong.copyWith(height: 1.1, color: z.ink),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The close view of one [part].
class _ClosePainter extends CustomPainter {
  const _ClosePainter(this.shape, this.part, this.palette);
  final FigureShape shape;
  final MusclePart part;
  final FigureTones palette;

  /// The widest the view gets, on wide cards.
  static const _widest = 78.0;

  @override
  void paint(Canvas canvas, Size size) {
    final geometry = FigureGeometry.of(shape, sideOfPart(part));
    final crop = _crops[part.muscle]!;
    final scale = math.min(
      math.min(size.width, _widest) / crop.width,
      size.height / crop.height,
    );
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2)
      ..scale(scale)
      ..translate(-crop.center.dx, -crop.center.dy)
      ..clipRect(crop);
    final quiet = Paint()
      ..color = figureFill(MuscleTone.none, palette: palette);
    // Without hair, which would hide the top of the back.
    canvas
      ..drawPath(geometry.body, Paint()..color = palette.body)
      ..drawPath(geometry.detail, Paint()..color = palette.detail);
    for (final path in geometry.muscles.values) {
      canvas.drawPath(path, quiet);
    }
    canvas
      ..drawPath(
        geometry.parts[part]!,
        Paint()..color = figureFill(MuscleTone.main),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_ClosePainter old) =>
      shape != old.shape || part != old.part || palette != old.palette;
}
