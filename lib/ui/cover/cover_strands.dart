/// The two covers that are made of strands (CV7): the thread, with a loop for
/// each set, and the braid, with a stripe for each set. Their shapes lie over
/// and under each other, so they are listed in the order they are painted and
/// carry their own step.
library;

import 'dart:math' as math;
import 'dart:ui';

import '../../domain/cover.dart';
import '../../theme/palettes.dart';
import '../cover_paths.dart';

String _f(double value) => value.toStringAsFixed(2);

Color _mix(Color a, Color b, double t) => Color.lerp(a, b, t)!;

/// The colour of exercise [k]. The first entry is the background.
Color _colorOf(int color, int k) => CoverPalette.covers[color][1 + k % 4];

/// How far a strand is mixed with the ground where it runs behind.
const _behind = 0.42;

/// What a strand is mixed with behind: the ground, or ink on the orange one,
/// where the mixture would not be seen.
Color _depth(int color) {
  final ground = CoverPalette.covers[color].first;
  return ground == CoverPalette.covers[CoverColor.peach.index].first
      ? CoverPalette.covers[CoverColor.orange.index].first
      : ground;
}

/// The gold strands of set [step], see `goldShapes`.
// policy: allow-public-api part of the cover component.
Map<int, Color> goldStrands(
  List<CoverShape> shapes,
  int color,
  int step,
  Color gold,
) => {
  for (final (i, shape) in shapes.indexed)
    if (shape.step == step)
      if (shape.part == CoverPart.front)
        i: gold
      else if (shape.part == CoverPart.back)
        i: _mix(gold, _depth(color), _behind),
};

/// Path data along [at] from [from] to [to], as [pieces] smooth curves.
String _curve(
  Offset Function(double t) at,
  double from,
  double to, {
  int pieces = 4,
}) {
  const near = 0.0001;
  final step = (to - from) / pieces;
  Offset slope(double t) => (at(t + near) - at(t - near)) / (2 * near);
  String point(Offset p) => '${_f(p.dx)} ${_f(p.dy)}';
  final d = StringBuffer('M${point(at(from))}');
  for (var i = 0; i < pieces; i++) {
    final a = from + i * step;
    final b = a + step;
    d.write(
      ' C${point(at(a) + slope(a) * (step / 3))} '
      '${point(at(b) - slope(b) * (step / 3))} ${point(at(b))}',
    );
  }
  return '$d';
}

/// A flat wave through the whole width, for cardio.
List<CoverShape> _waves(List<CoverExercise> rows, int color) {
  final height = 100 / rows.length;
  var step = 0;
  return [
    for (final (k, e) in rows.indexed)
      CoverShape(
        _curve(
          (x) => Offset(
            x,
            height * (k + 0.5) - height * 0.18 * math.sin(x * math.pi / 14),
          ),
          -7,
          107,
          pieces: 34,
        ),
        stroke: _colorOf(color, k),
        strokeWidth: math.min(11, height * 0.3),
        step: (step += e.sets) - e.sets,
      ),
  ];
}

/// How tall the loops of a muscle family are. Large muscles have large loops.
// policy: allow-public-api shared with the thread on a card.
double tallnessOf(CoverFamily family) => switch (family) {
  CoverFamily.legs => 1,
  CoverFamily.back => 0.95,
  CoverFamily.chest => 0.9,
  CoverFamily.cardio => 0.84,
  CoverFamily.shoulders => 0.8,
  CoverFamily.arms => 0.72,
  CoverFamily.core => 0.68,
};

/// One line of loops.
class _ThreadLine {
  const _ThreadLine(
    this.sets, {
    required this.first,
    required this.index,
    required this.places,
  });

  /// The exercise and family of each set.
  final List<(int, CoverFamily)> sets;

  /// The set of the workout the line starts with, counted from 0.
  final int first;
  final int index;

  /// Loops that fit in every line.
  final int places;
}

List<_ThreadLine> _threadLines(List<CoverExercise> rows, int sets) {
  final all = [
    for (final (k, e) in rows.indexed)
      for (var j = 0; j < e.sets; j++) (k, e.family),
  ];
  final count = switch (sets) {
    <= 7 => 1,
    <= 16 => 2,
    <= 33 => 3,
    _ => 4,
  };
  final inLine = (sets / count).ceil();
  return [
    for (var q = 0; q < count; q++)
      _ThreadLine(
        all.sublist(
          math.min(sets, q * inLine),
          math.min(sets, (q + 1) * inLine),
        ),
        first: q * inLine,
        index: q,
        places: inLine,
      ),
  ];
}

/// The shapes of the thread: first all strands behind, then the line at the
/// bottom, then the strands in front, so that each loop passes over the next.
// policy: allow-public-api part of the cover component.
List<CoverShape> threadShapes(List<CoverExercise> rows, int sets, int color) {
  if (rows.every((e) => e.family == CoverFamily.cardio)) {
    return _waves(rows, color);
  }
  final lines = _threadLines(rows, sets);
  final layers = (<CoverShape>[], <CoverShape>[], <CoverShape>[]);
  for (final line in lines) {
    if (line.sets.isNotEmpty) _addLoops(layers, line, lines.length, color);
  }
  return [...layers.$1, ...layers.$2, ...layers.$3];
}

void _addLoops(
  (List<CoverShape>, List<CoverShape>, List<CoverShape>) layers,
  _ThreadLine line,
  int lineCount,
  int color,
) {
  final single = lineCount == 1;
  final sets = line.sets;
  final height = (100 - (single ? 16 : 10)) / lineCount;
  var changes = 0;
  for (var i = 1; i < sets.length; i++) {
    if (sets[i].$1 != sets[i - 1].$1) changes++;
  }
  // A last line that is not full keeps the loops of the others.
  final places = math.max(sets.length, line.places);
  final unit = (single ? 76 : 84) / (places + 0.55 * changes + 0.9);
  final width = math.min(8.5, unit * 0.56);
  final floor =
      (single ? 8 : 5) +
      height * (line.index + 1) -
      (single ? 10 : 2) -
      width / 2;
  var x = (single ? 12 : 8) + unit * 0.5;
  var from = -3.0;
  for (final (i, (k, family)) in sets.indexed) {
    if (i > 0 && sets[i - 1].$1 != k) x += 0.55 * unit;
    final radius =
        (height - width - (single ? 20 : 5)) / 2 * tallnessOf(family);
    final loop = _Loop(
      x: x,
      floor: floor,
      radius: radius,
      lean: math.min(unit, radius * 0.5),
      unit: unit,
      width: width,
      color: _colorOf(color, k),
      step: line.first + i,
    );
    layers.$1.add(loop.back(_depth(color)));
    layers.$2.add(loop.line(from, x + 0.3));
    layers.$3.addAll(loop.front(CoverPalette.covers[color].first));
    from = x + unit - 0.3;
    x += unit;
    if (i == sets.length - 1) layers.$2.add(loop.line(from, 103));
  }
}

/// One turn of a thread, seen from the side.
// policy: allow-public-api shared with the thread on a card.
class ThreadLoop {
  const ThreadLoop({
    required this.x,
    required this.floor,
    required this.radius,
    required this.lean,
    required this.unit,
  });

  /// Where it starts on the floor, one [unit] before the next one.
  final double x;
  final double floor;
  final double radius;

  /// How far its front and back stand apart.
  final double lean;
  final double unit;

  /// The middle of the thread at [angle]: up on the right side in front, down
  /// behind on the left.
  Offset at(double angle) => Offset(
    x + angle / (2 * math.pi) * unit + lean * math.sin(angle),
    floor - radius + radius * math.cos(angle),
  );
}

class _Loop extends ThreadLoop {
  const _Loop({
    required super.x,
    required super.floor,
    required super.radius,
    required super.lean,
    required super.unit,
    required this.width,
    required this.color,
    required this.step,
  });
  final double width;
  final Color color;
  final int step;

  CoverShape _strand(
    String d,
    CoverPart part, {
    Color? stroke,
    double? strokeWidth,
  }) => CoverShape(
    d,
    stroke: stroke ?? color,
    strokeWidth: strokeWidth ?? width,
    step: step,
    part: part,
  );

  CoverShape back(Color depth) => _strand(
    _curve(at, math.pi - 0.05, 2 * math.pi + 0.05),
    CoverPart.back,
    stroke: _mix(color, depth, _behind),
  );

  CoverShape line(double from, double to) =>
      _strand('M${_f(from)} ${_f(floor)} H${_f(to)}', CoverPart.front);

  List<CoverShape> front(Color ground) => [
    _strand(
      _curve(at, 0.5, math.pi - 0.12),
      CoverPart.gap,
      stroke: ground,
      strokeWidth: width + math.min(3.4, unit * 0.35),
    ),
    _strand(_curve(at, -0.03, math.pi + 0.03), CoverPart.front),
    _strand(
      _curve(
        (t) => at(t) - Offset(width * 0.16, width * 0.16),
        0.55,
        math.pi - 0.6,
      ),
      CoverPart.shine,
      stroke: _mix(color, CoverPalette.strandLight, 0.4),
      strokeWidth: width * 0.17,
    ),
  ];
}

/// A band without a gap where the stripes of its sets would be finer than this.
const _finest = 3.0;

/// Bands that run from left to right and change places with their neighbours.
// policy: allow-public-api shared with the braid on a card.
class BraidLayout {
  BraidLayout({
    required this.stripes,
    required this.stripe,
    required this.gap,
    required this.start,
    required this.length,
    required this.crossings,
    required double middle,
    required double sway,
  }) {
    _place(middle, sway);
  }

  /// The stripes of each band, the height of one and the room between bands.
  final List<int> stripes;
  final double stripe;
  final double gap;

  /// Where the first crossing starts, and how long each is.
  final double start;
  final double length;
  final int crossings;

  /// The middle of each band before every crossing and after the last.
  final _places = <List<double>>[];

  double heightOf(int band) => stripes[band] * stripe;

  /// One band alone sways around [middle].
  void _place(double middle, double sway) {
    final n = stripes.length;
    final sets = stripes.fold(0, (sum, count) => sum + count);
    final order = [for (var k = 0; k < n; k++) k];
    for (var q = 0; q <= crossings; q++) {
      final middles = List.filled(n, middle);
      var y = middle - (stripe * sets + gap * (n - 1)) / 2;
      for (final k in order) {
        middles[k] = y + heightOf(k) / 2;
        y += heightOf(k) + gap;
      }
      if (n == 1) middles[0] = middle + (q.isOdd ? sway : -sway);
      _places.add(middles);
      for (var i = q % 2; i < n - 1; i += 2) {
        final above = order[i];
        order[i] = order[i + 1];
        order[i + 1] = above;
      }
    }
  }

  /// The bands in crossing [q], those behind first. Over and under take turns.
  List<int> layersOf(int q) {
    bool isOver(int k) => (_places[q + 1][k] > _places[q][k]) == q.isEven;
    final all = [for (var k = 0; k < stripes.length; k++) k];
    return [...all.where((k) => !isOver(k)), ...all.where(isOver)];
  }

  /// A point of [band] in crossing [q], [beside] its middle. [t] is 0 to 1,
  /// before and after that it goes straight on.
  Offset at(int q, int band, double beside, double t) {
    final from = _places[q][band];
    final change = _places[q + 1][band] - from;
    final v = t.clamp(0.0, 1.0);
    final slope = change * 6 * v * (1 - v) / length;
    final size = math.sqrt(1 + slope * slope);
    return Offset(
      start + length * (q + t) - slope / size * beside,
      from + change * v * v * (3 - 2 * v) + beside / size,
    );
  }
}

/// The shapes of the braid. The exercises run from left to right and change
/// places with their neighbours, over and under in turn.
// policy: allow-public-api part of the cover component.
List<CoverShape> braidShapes(List<CoverExercise> rows, int color) {
  final n = rows.length;
  final cardio = n == 1 && rows.single.family == CoverFamily.cardio;
  final stripes = cardio ? [4] : [for (final e in rows) e.sets];
  final sets = stripes.fold(0, (sum, count) => sum + count);
  final few = n < 3;
  final gap = switch (n) {
    1 => 0.0,
    2 => 16.0,
    _ => math.min(8.0, 26 / n),
  };
  final crossings = few ? 1 : (n > 5 ? 5 : 3);
  final length = few ? 132.0 : 100 / (crossings - 1);
  final layout = BraidLayout(
    stripes: stripes,
    stripe: math.min(
      few ? (sets < 4 ? 20 : 11) : 17,
      ((few ? 62 : 88) - gap * (n - 1)) / sets,
    ),
    gap: gap,
    start: few ? -16 : -length / 2,
    length: length,
    crossings: crossings,
    middle: 50,
    sway: 12,
  );
  var step = 0;
  final firstSteps = [for (final e in rows) (step += e.sets) - e.sets];
  return [
    for (var q = 0; q < crossings; q++)
      for (final k in layout.layersOf(q))
        ..._band(layout, q, k, color, firstSteps[k], cardio: cardio),
  ];
}

Iterable<CoverShape> _band(
  BraidLayout layout,
  int q,
  int k,
  int color,
  int firstStep, {
  required bool cardio,
}) sync* {
  CoverShape shape(
    double beside,
    double width, {
    int set = 0,
    double cut = 0,
    bool gap = false,
  }) {
    // A little longer, so that no seam shows.
    final over = cut == 0 ? 0.4 / layout.length : 0.0;
    return CoverShape(
      _curve(
        (t) => layout.at(q, k, beside, t),
        cut - over,
        1 - cut + over,
        pieces: 6,
      ),
      stroke: gap ? CoverPalette.covers[color].first : _colorOf(color, k),
      strokeWidth: width,
      step: firstStep + (cardio ? 0 : set),
      part: gap ? CoverPart.gap : CoverPart.front,
    );
  }

  final height = layout.heightOf(k);
  final count = layout.stripes[k];
  final stripe = layout.stripe;
  if (layout.stripes.length > 1) {
    final around = math.min(6.0, layout.gap * 0.9);
    yield shape(0, height + around, cut: 0.06, gap: true);
  }
  if (stripe < _finest) {
    yield shape(0, height);
    return;
  }
  for (var j = 0; j < count; j++) {
    yield shape((j - (count - 1) / 2) * stripe, stripe * 0.7, set: j);
  }
}
