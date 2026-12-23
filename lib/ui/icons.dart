import 'package:material_ui/material_ui.dart';

import '../domain/exercise.dart';
import '../theme/zenith_tokens.dart';

part 'icons/icon_paths.dart';

/// The icons of docs/design/data/icons.json. No other icon set is used.
enum ZIcon {
  back,
  next,
  down,
  add,
  less,
  close,
  check,
  minimise,
  moreHorizontal,
  moreVertical,
  home,
  workouts,
  insights,
  search,
  info,
  edit,
  delete,
  folder,
  swap,
  drag,
  duplicate,
  cover,
  picture,
  turn,
  expand,
}

/// A drawing on 24 × 24: strokes [width] wide and, for a few, filled dots.
class _Art {
  _Art(this.lines, {this.width = 2, this.dots});
  final Path lines;
  final double width;
  final Path? dots;
}

class _ArtPainter extends CustomPainter {
  const _ArtPainter(this.art, this.color, this.stroke);
  final _Art art;
  final Color color;
  final double? stroke;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..scale(size.width / 24, size.height / 24)
      ..drawPath(
        art.lines,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke ?? art.width
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = color,
      );
    if (art.dots case final dots?) {
      canvas.drawPath(dots, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_ArtPainter old) =>
      art != old.art || color != old.color || stroke != old.stroke;
}

Widget _draw(
  BuildContext context,
  _Art art,
  double size, {
  Color? color,
  double? stroke,
}) => ExcludeSemantics(
  child: SizedBox.square(
    dimension: size,
    child: Center(
      child: CustomPaint(
        size: Size.square(size),
        painter: _ArtPainter(
          art,
          color ?? DefaultTextStyle.of(context).style.color ?? context.z.ink,
          stroke,
        ),
      ),
    ),
  ),
);

/// Draws an icon in the current text colour.
class ZGlyph extends StatelessWidget {
  const ZGlyph(this.icon, {this.size = 24, this.color, this.stroke, super.key});
  final ZIcon icon;
  final double size;
  final Color? color;

  /// Line width on the 24 × 24 drawing, for places that draw an icon bolder
  /// than its data, like a small check.
  final double? stroke;

  @override
  Widget build(BuildContext context) =>
      _draw(context, _iconArt(icon), size, color: color, stroke: stroke);
}

/// Icon in a filled square, corner 12. The icon is 26 in a square of 48.
class EquipmentIcon extends StatelessWidget {
  const EquipmentIcon(this.equipment, {this.size = 48, super.key});
  final Equipment equipment;
  final double size;

  static const _labels = {
    Equipment.barbell: 'Barbell',
    Equipment.dumbbell: 'Dumbbell',
    Equipment.machine: 'Machine',
    Equipment.cable: 'Cable',
    Equipment.bodyweight: 'Bodyweight',
  };

  @override
  Widget build(BuildContext context) => Semantics(
    label: _labels[equipment],
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: context.z.page,
        borderRadius: BorderRadius.circular(ZSize.iconCorner),
      ),
      alignment: Alignment.center,
      child: _draw(
        context,
        _equipmentArt(equipment),
        size * 26 / 48,
        color: context.z.ink,
        stroke: 2.2,
      ),
    ),
  );
}

/// 1 (Bad) to 5 (Great), in the current text colour. A face is its eyes and
/// mouth; the circle around it belongs to the button it stands on.
class MoodFace extends StatelessWidget {
  const MoodFace(this.mood, {this.size = 38, super.key});
  final int mood;
  final double size;

  @override
  Widget build(BuildContext context) {
    final (label, art) = _moods[(mood - 1).clamp(0, 4)];
    return Semantics(label: label, child: _draw(context, art, size));
  }
}
