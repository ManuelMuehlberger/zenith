import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/muscle.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/figure.dart';
import '../../ui/figure/geometry.dart';
import '../../ui/figure_paths.dart';
import '../../ui/press.dart';

const _cardHeight = 380.0;
const _figureWidth = 142.0;
const _figureHeight = 310.0;

/// Female or male. The chosen figure is coloured and ringed, the other grey.
// policy: allow-public-api a step of the first start.
class FigureStep extends StatelessWidget {
  const FigureStep({
    required this.selected,
    required this.onSelected,
    super.key,
  });

  /// Null until one is chosen.
  final FigureShape? selected;
  final ValueChanged<FigureShape> onSelected;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: ZSize.margin - 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        Text(
          'It shows which muscles you trained.',
          style: ZText.body.copyWith(color: context.z.inkSoft),
        ),
        const SizedBox(height: 22),
        Row(
          spacing: ZSize.gap,
          children: [
            Expanded(
              child: _card(context, FigureShape.female, 'Female figure'),
            ),
            Expanded(child: _card(context, FigureShape.male, 'Male figure')),
          ],
        ),
      ],
    ),
  );

  Widget _card(BuildContext context, FigureShape shape, String label) {
    final chosen = shape == selected;
    const corner = BorderRadius.all(Radius.circular(ZSize.cardCorner));
    return ZTap(
      label: label,
      selected: chosen,
      corner: ZSize.cardCorner,
      onTap: () => onSelected(shape),
      child: Container(
        height: _cardHeight,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: context.z.card, borderRadius: corner),
        foregroundDecoration: chosen
            ? BoxDecoration(
                border: Border.all(color: context.z.selected, width: 3),
                borderRadius: corner,
              )
            : null,
        child: SizedBox(
          width: _figureWidth,
          height: _figureHeight,
          child: chosen ? _coloured(shape) : _grey(context, shape),
        ),
      ),
    );
  }

  Widget _coloured(FigureShape shape) => BodyFigure(
    shape: shape,
    side: FigureSide.front,
    tones: {for (final muscle in Muscle.values) muscle: MuscleTone.main},
    semanticLabel: '',
  );

  // BodyFigure has no tone for a muscle of a figure that is not chosen.
  Widget _grey(BuildContext context, FigureShape shape) => CustomPaint(
    size: Size.infinite,
    painter: _GreyFigure(
      FigureGeometry.of(shape, FigureSide.front),
      context.z.onNightSoft,
      context.art.figure,
    ),
  );
}

/// The front of a figure with every muscle grey.
class _GreyFigure extends CustomPainter {
  const _GreyFigure(this.geometry, this.muscles, this.tones);
  final FigureGeometry geometry;
  final Color muscles;
  final FigureTones tones;

  @override
  void paint(Canvas canvas, Size size) {
    // Placed like BodyFigure: as large as fits, x = 0 in the middle.
    final scale = math.min(
      size.width / figureWidth,
      size.height / figureHeight,
    );
    canvas
      ..translate(size.width / 2, (size.height - figureHeight * scale) / 2)
      ..scale(scale);
    void fill(Path path, Color color) =>
        canvas.drawPath(path, Paint()..color = color);
    fill(geometry.behind, tones.ponytail);
    fill(geometry.body, tones.body);
    fill(geometry.detail, tones.detail);
    for (final path in geometry.muscles.values) {
      fill(path, muscles);
    }
    fill(geometry.hair, tones.hair);
    fill(geometry.ponytail, tones.ponytail);
  }

  @override
  bool shouldRepaint(_GreyFigure old) =>
      geometry != old.geometry || muscles != old.muscles || tones != old.tones;
}
