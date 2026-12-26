import 'dart:math' as math;
import 'dart:ui';

import '../../domain/cover.dart';
import '../cover/cover_strands.dart';
import 'card_canvas.dart';

/// Loops that still read as loops in one line of a card.
const _inLine = 26;

/// The thread on a card: a loop for each set, a line of its own for every 26.
// policy: allow-public-api part of the picture on a card.
void paintThread(CardCanvas card, List<CoverExercise> rows) {
  if (rows.every((e) => e.family == CoverFamily.cardio)) return _wave(card);
  final loops = [
    for (final (k, e) in rows.indexed)
      for (var j = 0; j < e.sets; j++) (k, e.family),
  ];
  final lines = (loops.length / _inLine).ceil();
  final inLine = (loops.length / lines).ceil();
  final tallest = rows.map((e) => tallnessOf(e.family)).reduce(math.max);
  // From below the words to a little above the buttons.
  const top = 8.0;
  final height = (card.foot - 20 - top) / lines;
  for (var q = 0; q < lines; q++) {
    _line(
      card,
      loops.sublist(q * inLine, math.min(loops.length, (q + 1) * inLine)),
      floor: top + height * (q + 1),
      height: height - (lines > 1 ? 10 : 0),
      tallest: tallest,
    );
  }
}

void _line(
  CardCanvas card,
  List<(int, CoverFamily)> loops, {
  required double floor,
  required double height,
  required double tallest,
}) {
  const margin = 16.0;
  var changes = 0;
  for (var i = 1; i < loops.length; i++) {
    if (loops[i].$1 != loops[i - 1].$1) changes++;
  }
  final between = changes < 5 ? 20.0 : 11.0;
  const room = cardArtWidth - 2 * margin;
  final unit = math.min(
    56.0,
    (room - between * changes) / (loops.length + 0.25 * (changes + 1)),
  );
  final width = (unit * 0.52).clamp(4.6, 12.5);
  final used = unit * (loops.length + 0.25 * (changes + 1)) + between * changes;
  var x = margin + (room - used) / 2 + unit * 0.25;
  var from = -10.0;
  final y = floor - width / 2;
  final lines = <(Path, Color)>[];
  final turns = <(ThreadLoop, Color)>[];
  Path flat(double a, double b) => Path()
    ..moveTo(a, y)
    ..lineTo(b, y);
  for (final (i, (k, family)) in loops.indexed) {
    if (i > 0 && loops[i - 1].$1 != k) x += between + unit * 0.25;
    final share = tallnessOf(family) / tallest;
    final radius = (height - width) / 2 * (0.2 + 0.8 * share);
    final loop = ThreadLoop(
      x: x,
      floor: y,
      radius: radius,
      lean: math.min(radius * 0.42, unit * 1.15),
      unit: unit,
    );
    final color = card.colorOf(k);
    lines.add((flat(from, x + 0.5), color));
    turns.add((loop, color));
    x += unit;
    from = x - 0.5;
  }
  lines.add((flat(from, cardArtWidth + 10), card.colorOf(loops.last.$1)));
  paintLoops(card, lines, turns, width);
}

/// Behind, on the floor, in front: so each loop passes over the next one.
/// [turns] start at [ThreadLoop.x], [lines] are what lies between them.
// policy: allow-public-api part of the picture on a card.
void paintLoops(
  CardCanvas card,
  List<(Path, Color)> lines,
  List<(ThreadLoop, Color)> turns,
  double width,
) => card.strands(() {
  for (final (loop, color) in turns) {
    card.tubeBehind(
      strandPath(loop.at, math.pi - 0.05, 2 * math.pi + 0.05),
      color,
      width,
    );
  }
  for (final (path, color) in lines) {
    card.tube(path, color, width);
  }
  for (final (loop, color) in turns) {
    card
      ..cut(
        strandPath(loop.at, 0.45, math.pi - 0.14),
        width + math.min(6, loop.unit * 0.3),
      )
      ..tube(strandPath(loop.at, -0.03, math.pi + 0.03), color, width);
  }
});

/// One wave for a workout of cardio alone.
void _wave(CardCanvas card) {
  final middle = card.foot / 2;
  card.tube(
    strandPath(
      (x) => Offset(x, middle - 38 * math.sin(x / cardArtWidth * math.pi * 5)),
      -10,
      cardArtWidth + 10,
      pieces: 24,
    ),
    card.look.art.first,
    15,
  );
}

/// The braid on a card: a stripe for each set, whole bands where they would be
/// too fine.
// policy: allow-public-api part of the picture on a card.
void paintBraid(CardCanvas card, List<CoverExercise> rows) {
  final count = rows.length;
  final cardio = count == 1 && rows.single.family == CoverFamily.cardio;
  final stripes = cardio ? [5] : [for (final e in rows) e.sets];
  final sets = stripes.fold(0, (sum, n) => sum + n);
  final gap = count > 1 ? math.min(16.0, 58 / count) : 0.0;
  final sway = count == 1 ? 26.0 : 0.0;
  final room = card.foot - 16 - 2 * sway;
  // A few sets still make a band.
  final stripe = math.min(
    math.max(17.0, 64 / sets),
    (room - gap * (count - 1)) / sets,
  );
  final (length, start, crossings) = switch (count) {
    < 3 => (200.0, -339.0, 5),
    < 6 => (108.0, -108.0, 5),
    _ => (62.0, -124.0, 9),
  };
  final layout = BraidLayout(
    stripes: stripes,
    stripe: stripe,
    gap: gap,
    start: start,
    length: length,
    crossings: crossings,
    middle: 8 + (card.foot - 16) / 2,
    sway: sway,
  );
  card.strands(() {
    card.canvas.translate(-card.swipe * 90, 0);
    for (var q = 0; q < crossings; q++) {
      for (final k in layout.layersOf(q)) {
        _band(card, layout, q, k);
      }
    }
  });
}

void _band(CardCanvas card, BraidLayout layout, int q, int k) {
  final over = 0.6 / layout.length;
  Path along(double beside, double from) =>
      strandPath((t) => layout.at(q, k, beside, t), from, 1 - from);
  void run(double beside, Color color, double width) =>
      card.stroke(along(beside, -over), color, width);

  final height = layout.heightOf(k);
  final count = layout.stripes[k];
  final color = card.colorOf(k);
  if (layout.stripes.length > 1) {
    card.cut(along(0, 0.06), height + math.min(9, layout.gap));
  }
  if (layout.stripe < 5) return run(0, color, height);
  for (var j = 0; j < count; j++) {
    run((j - (count - 1) / 2) * layout.stripe, color, layout.stripe * 0.66);
  }
}
