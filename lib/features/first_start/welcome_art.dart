import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/cover.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/cover/cover_painting.dart';
import '../../ui/cover_paths.dart';

const _columns = 4;
const _rows = 5;

/// The shapes in the order they are dealt to the tiles.
const _families = [
  CoverFamily.chest,
  CoverFamily.shoulders,
  CoverFamily.back,
  CoverFamily.arms,
  CoverFamily.chest,
  CoverFamily.legs,
  CoverFamily.shoulders,
  CoverFamily.core,
];

/// The shape of a family, as a cover of one set draws it.
Path _shape(CoverFamily family) => parseCoverPath(
  coverArt(
    CoverSpec(
      style: CoverStyle.mosaic,
      color: CoverColor.orange,
      exercises: [CoverExercise(family: family, sets: 1, firstReps: 8)],
    ),
  ).shapes.last.d,
);

/// The tiles at the top of the welcome page, the same in both appearances. It
/// stands still: nothing loops (MO1).
// policy: allow-public-api the picture of the welcome step.
class WelcomeArt extends StatelessWidget {
  const WelcomeArt({required this.height, super.key});
  final double height;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ClipRRect(
      borderRadius: const BorderRadius.vertical(
        bottom: Radius.circular(ZSize.cardCorner),
      ),
      child: CustomPaint(
        size: Size(double.infinity, height),
        painter: const _Tiles(ZColors.light),
      ),
    ),
  );
}

class _Tiles extends CustomPainter {
  const _Tiles(this.z);
  final ZColors z;

  /// Ground and shape of the six kinds of tile.
  List<(Color, Color)> get _colors {
    final orange = CoverPalette.tiles[CoverColor.orange.index];
    final steel = CoverPalette.tiles[CoverColor.steel.index];
    return [...orange, steel[1], (z.trainingRaised, orange[1].$1)];
  }

  @override
  void paint(Canvas canvas, Size size) {
    final colors = _colors;
    final shapes = {for (final family in _families) family: _shape(family)};
    final width = size.width / _columns;
    final height = size.height / _rows;
    canvas.drawRect(Offset.zero & size, Paint()..color = z.ink);
    for (var i = 0; i < _columns * _rows; i++) {
      final (ground, ink) = colors[(i * 7 + i ~/ _columns * 3) % colors.length];
      final tile = Rect.fromLTWH(
        i % _columns * width,
        i ~/ _columns * height,
        width,
        height,
      );
      canvas
        ..save()
        ..clipRect(tile)
        ..drawRect(tile, Paint()..color = ground)
        ..translate(tile.center.dx, tile.center.dy)
        ..rotate(i * 3 % 4 * math.pi / 2)
        ..scale(width / 100, height / 100)
        ..translate(-50, -50)
        ..drawPath(
          shapes[_families[(i * 5 + 3) % _families.length]]!,
          Paint()..color = ink,
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_Tiles old) => z != old.z;
}
