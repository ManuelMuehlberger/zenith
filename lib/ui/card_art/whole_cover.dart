import 'dart:math' as math;
import 'dart:ui';

import '../../domain/cover.dart';
import '../../theme/palettes.dart';
import '../cover/cover_painting.dart';
import '../cover_paths.dart';
import 'card_canvas.dart';
import 'whole_strands.dart';

/// Paints the cover of a workout over a whole card: the same exercises and
/// sets in the same style, drawn anew for the room there. While the card is
/// swiped its pieces move.
// policy: allow-public-api part of the picture on a card.
void paintWholeCover(CardCanvas card, CoverSpec spec) {
  final (:rows, :isGhost) = coverRows(spec);
  if (isGhost) {
    card.canvas.saveLayer(
      null,
      Paint()
        ..color = CardArtPalette.shade.withValues(
          alpha: CoverPalette.ghostOpacity,
        ),
    );
  }
  switch (spec.style) {
    case CoverStyle.mosaic:
      _mosaic(card, rows);
    case CoverStyle.rings:
      _rings(card, rows);
    case CoverStyle.horizon:
      _horizon(card, rows);
    case CoverStyle.bloom:
      _bloom(card, rows);
    case CoverStyle.thread:
      paintThread(card, rows);
    case CoverStyle.braid:
      paintBraid(card, rows);
  }
  if (isGhost) card.canvas.restore();
}

final _shapes = [
  for (final family in CoverFamily.values) parseCoverPath(familyShape(family)),
];

/// One tile with the shape of [family], turned by [turns] quarters.
// policy: allow-public-api part of the picture on a card.
void paintTile(
  CardCanvas card,
  Rect cell,
  CoverFamily family, {
  required Color ground,
  required Color ink,
  required double turns,
}) {
  final canvas = card.canvas
    // A little larger, so that no gap shows between tiles.
    ..drawRect(
      Rect.fromLTRB(cell.left, cell.top, cell.right + 0.6, cell.bottom + 0.6),
      Paint()..color = ground,
    )
    ..save()
    ..clipRect(cell)
    ..translate(cell.center.dx, cell.center.dy)
    ..scale(cell.width / 100, cell.height / 100)
    ..rotate(turns * math.pi / 2)
    ..translate(-50, -50);
  card.fill(_shapes[family.index], ink);
  canvas.restore();
}

void _mosaic(CardCanvas card, List<CoverExercise> rows) {
  final cells = [
    for (final (k, e) in rows.indexed)
      for (var j = 0; j < e.sets; j++) (k, j, e.family),
  ];
  final count = cells.length;
  final lines = math.max(1, (math.sqrt(count) * 0.86).round());
  final height = card.height / lines;
  var i = 0;
  for (var y = 0; y < lines; y++) {
    final inLine = count ~/ lines + (y < count % lines ? 1 : 0);
    final width = cardArtWidth / inLine;
    for (var x = 0; x < inLine; x++) {
      final (k, j, family) = cells[i++];
      final (ground, ink) = card.tiles[k % 4];
      paintTile(
        card,
        Rect.fromLTWH(x * width, y * height, width, height),
        family,
        ground: ground,
        ink: ink,
        turns: j % 4 + card.swipe * ((x + y).isOdd ? 1 : -1),
      );
    }
  }
}

void _rings(CardCanvas card, List<CoverExercise> rows) {
  final count = rows.length;
  final outer = (card.height * 0.545).clamp(96.0, 150.0);
  final center = Offset(cardArtWidth - outer * 0.62, outer + 2);
  final step = (outer - 10) / count;
  final width = step * 0.8;
  for (final (k, e) in rows.indexed) {
    final radius = outer - step * k - width / 2;
    final gap = e.sets > 1 ? math.min(0.5, (count < 6 ? 6 : 4) / radius) : 0.0;
    final turn = card.swipe * (k.isOdd ? 1 : -1) * (70 + 22 * k) / 57.3;
    for (var j = 0; j < e.sets; j++) {
      final from = j / e.sets * 2 * math.pi + k * 0.55 + turn;
      card.stroke(
        ringPiece(
          center,
          radius,
          from + gap / 2,
          from + 2 * math.pi / e.sets - gap / 2,
        ),
        card.colorOf(k),
        width,
      );
    }
  }
}

void _horizon(CardCanvas card, List<CoverExercise> rows) {
  final look = card.look;
  final swipe = card.swipe;
  card.fill(
    Path()..addOval(
      Rect.fromCircle(
        center: Offset(236 - 70 * swipe, 52 + 70 * swipe * swipe),
        radius: 44,
      ),
    ),
    look.sun,
  );
  if (rows.every((e) => e.family == CoverFamily.cardio)) {
    return _rollingHills(card);
  }
  const base = 66.0;
  final count = rows.length;
  for (final (k, e) in rows.indexed) {
    final y = base + k * (card.height - base - 16) / count;
    final height = (52 - 20 * k / count) * math.min(1, 3.6 / count + 0.35);
    final peaks = math.max(2, e.sets);
    final offset = (k * 0.37 + e.firstReps * 0.13) % 1;
    final path = Path()..moveTo(-140, card.height + 6);
    for (var j = -3; j <= peaks + 3; j++) {
      final x = (j + offset) / peaks * cardArtWidth;
      final up = height * (0.62 + 0.38 * ((j + k * 2 + peaks) % 3) / 2);
      path
        ..lineTo(x, y + 18)
        ..lineTo(x + cardArtWidth / 2 / peaks, y + 18 - up);
    }
    path
      ..lineTo(cardArtWidth + 140, card.height + 6)
      ..close();
    card.raised(
      path.shift(Offset(-swipe * (14 + 14 * k), 0)),
      Color.lerp(look.far, look.near, count > 1 ? k / (count - 1) : 0.5)!,
    );
  }
}

/// Soft hills for a workout of cardio alone.
void _rollingHills(CardCanvas card) {
  for (var k = 0; k < 4; k++) {
    final high = 17.0 - 3 * k;
    final wave = 2 * math.pi * (1.2 + 0.25 * k) / cardArtWidth;
    final path =
        strandPath(
            (x) =>
                Offset(x, 88.0 + k * 30 - high * math.sin(x * wave + k * 1.9)),
            -140,
            cardArtWidth + 140,
            pieces: 24,
          )
          ..lineTo(cardArtWidth + 140, card.height + 6)
          ..lineTo(-140, card.height + 6)
          ..close();
    card.raised(
      path.shift(Offset(-card.swipe * (14 + 18 * k), 0)),
      Color.lerp(card.look.far, card.look.near, k / 3)!,
    );
  }
}

void _bloom(CardCanvas card, List<CoverExercise> exercises) {
  // One or two exercises take turns, a lone petal is no flower.
  final rows = exercises.length > 2
      ? exercises
      : [for (var k = 0; k < 6; k++) exercises[k % exercises.length]];
  final count = rows.length;
  final size = (card.height / 232).clamp(0.8, 1.2);
  final half = math.min(48.0, 225 / count);
  final canvas = card.canvas
    ..save()
    ..translate(206, 122 * size)
    ..scale(size);
  for (final inner in [false, true]) {
    for (final (k, e) in rows.indexed) {
      final length = math.min(128.0, 74.0 + e.sets * 13) * (inner ? 0.5 : 1);
      final angle = k * 360 / count + 22;
      // The petals fold together at the top.
      final folded =
          angle + card.swipe.abs() * (angle < 180 ? -angle : 360 - angle);
      canvas
        ..save()
        ..rotate(folded * math.pi / 180);
      card.fill(
        petalPath(length, half * (inner ? 0.45 : 1)),
        inner
            ? card.look.flat
            : card.colorOf(exercises.length > 2 ? k : k % exercises.length),
      );
      canvas.restore();
    }
  }
  card.fill(
    Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: 16)),
    card.look.art[2],
  );
  canvas.restore();
}
