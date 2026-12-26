/// The port of `cover(style, w)` in `docs/design/prototypes/plan.html` (CV1).
/// Shapes are SVG path data on a square of 100, so that they can be compared
/// with `covers.json`.
library;

import 'dart:math' as math;
import 'dart:ui';

import '../domain/cover.dart';
import '../theme/palettes.dart';
import 'cover/cover_strands.dart';

/// What a stroke of a thread or a braid is: a strand in front or behind, the
/// gap around one that passes over others, or the light on it.
// policy: allow-public-api part of the cover component.
enum CoverPart { front, back, gap, shine }

/// One path of a cover, filled or stroked.
// policy: allow-public-api part of the cover component.
class CoverShape {
  const CoverShape(
    this.d, {
    this.fill,
    this.stroke,
    this.strokeWidth = 0,
    this.transform,
    this.ringRadius,
    this.step,
    this.part = CoverPart.front,
  });
  final String d;
  final Color? fill;
  final Color? stroke;
  final double strokeWidth;

  /// An SVG transform list, as in the prototype.
  final String? transform;

  /// Set for the ring of an exercise with one set. Its arc starts and ends
  /// almost in the same point, so it is painted as a circle of this radius.
  final double? ringRadius;

  /// The step that brings this shape, counted from 0, where the order of the
  /// shapes does not tell it.
  final int? step;
  final CoverPart part;
}

/// Shapes [from] to [to] of a cover, without the last, that belong to one step
/// and are painted after each other.
// policy: allow-public-api part of the cover component.
typedef CoverRun = ({int step, int from, int to});

/// The geometry of one cover.
// policy: allow-public-api part of the cover component.
class CoverArt {
  const CoverArt({
    required this.background,
    required this.shapes,
    required this.sets,
    required this.shapesPerStep,
    this.strands = false,
    this.ghost = false,
  });
  final Color background;
  final List<CoverShape> shapes;

  /// The sets the picture is made of.
  final int sets;

  /// Shapes that appear together while the cover is built up: a tile and its
  /// ground, an arc, a hill or a petal. Not used for [strands].
  final int shapesPerStep;

  /// A thread or a braid. Its shapes carry their own step, because they are not
  /// painted in the order of the sets, and it has a step for each set.
  final bool strands;
  final bool ghost;

  int get steps => strands ? sets : (shapes.length / shapesPerStep).ceil();

  int stepOf(int shape) => shapes[shape].step ?? shape ~/ shapesPerStep;

  /// All shapes in the order they are painted.
  List<CoverRun> get runs {
    final runs = <CoverRun>[];
    var from = 0;
    for (var i = 1; i <= shapes.length; i++) {
      if (i < shapes.length && stepOf(i) == stepOf(from)) continue;
      runs.add((step: stepOf(from), from: from, to: i));
      from = i;
    }
    return runs;
  }

  /// How many steps are there once [visibleSets] sets are. All of them without
  /// a number, and always for the ghost.
  int stepsFor(int? visibleSets) => visibleSets == null || ghost
      ? steps
      : (steps * visibleSets.clamp(0, sets) / sets).ceil();

  /// The set, counted from 1, that brings [step], counted from 0.
  int setOfStep(int step) => step * sets ~/ steps + 1;
}

/// The workout that stands in for one without exercises (CV3).
const _ghost = [
  CoverExercise(family: CoverFamily.chest, sets: 4, firstReps: 8),
  CoverExercise(family: CoverFamily.back, sets: 3, firstReps: 8),
  CoverExercise(family: CoverFamily.legs, sets: 3, firstReps: 8),
  CoverExercise(family: CoverFamily.arms, sets: 3, firstReps: 8),
];

/// `SHAPE`, in the order of [CoverFamily].
const _families = [
  'M0 0 A50 50 0 0 0 100 0 Z M0 100 A50 50 0 0 1 100 100 Z',
  'M0 0 H100 L50 100 Z',
  'M0 100 A100 100 0 0 1 100 0 V46 A54 54 0 0 0 46 100 Z',
  'M0 100 V0 A100 100 0 0 1 100 100 Z',
  'M50 10 A40 40 0 1 1 49.9 10 Z',
  'M12 0 H44 V100 H12 Z M56 0 H88 V100 H56 Z',
  'M0 0 H100 V38 A25 25 0 0 1 50 38 A25 25 0 0 0 0 38 Z '
      'M0 72 A25 25 0 0 1 50 72 A25 25 0 0 0 100 72 V100 H0 Z',
];

/// Two units larger than its cell, so that no gap shows between tiles.
const _tileGround = 'M0 0 H102 V102 H0 Z';

/// The exercises a cover is drawn from: those with sets, or without any the
/// workout that stands in (CV3).
// policy: allow-public-api part of the cover component.
({List<CoverExercise> rows, bool isGhost}) coverRows(CoverSpec spec) {
  final own = [
    for (final e in spec.exercises)
      if (e.sets > 0) e,
  ];
  return (rows: own.isEmpty ? _ghost : own, isGhost: own.isEmpty);
}

/// The path data of the tile of [family] on a square of 100.
// policy: allow-public-api part of the cover component.
String familyShape(CoverFamily family) => _families[family.index];

/// Computes the picture of [spec].
// policy: allow-public-api part of the cover component.
CoverArt coverArt(CoverSpec spec) {
  final (:rows, :isGhost) = coverRows(spec);
  final sets = rows.fold(0, (sum, e) => sum + e.sets);
  final color = spec.color.index;
  final shapes = switch (spec.style) {
    CoverStyle.mosaic => _mosaic(rows, sets, color),
    CoverStyle.rings => _rings(rows, color),
    CoverStyle.horizon => _horizon(rows, sets, color),
    CoverStyle.bloom => _bloom(rows, color),
    CoverStyle.thread => threadShapes(rows, sets, color),
    CoverStyle.braid => braidShapes(rows, color),
  };
  final strands =
      spec.style == CoverStyle.thread || spec.style == CoverStyle.braid;
  return CoverArt(
    background: CoverPalette.covers[color].first,
    shapes: shapes,
    sets: sets,
    shapesPerStep: spec.style == CoverStyle.mosaic
        ? 2
        : math.max(1, (shapes.length / sets).ceil()),
    strands: strands,
    ghost: isGhost,
  );
}

/// The shapes that are gold for set [set] of exercise [exercise], both counted
/// from 0 among those with sets (CO7): the piece of the set, its tile and the
/// shape on it, the sun, the petal of the exercise, the loop or the stripe.
// policy: allow-public-api part of the cover component.
Map<int, Color> goldShapes(
  CoverSpec spec, {
  required int exercise,
  required int set,
  required Color gold,
}) {
  final rows = [
    for (final e in spec.exercises)
      if (e.sets > 0) e,
  ];
  if (exercise >= rows.length) return const {};
  final piece = rows.take(exercise).fold(set, (sum, e) => sum + e.sets);
  final onPeach = spec.color == CoverColor.white
      ? CoverPalette.goldOnPeach
      : gold;
  return switch (spec.style) {
    CoverStyle.mosaic => {
      2 * piece: CoverPalette.goldTile,
      2 * piece + 1: gold,
    },
    CoverStyle.rings => {piece: onPeach},
    CoverStyle.horizon => {0: onPeach},
    CoverStyle.bloom => {exercise: onPeach},
    CoverStyle.thread || CoverStyle.braid => goldStrands(
      coverArt(spec).shapes,
      spec.color.index,
      piece,
      onPeach,
    ),
  };
}

String _f(num value) => value.toStringAsFixed(2);

/// The colour of exercise [k]. The first entry is the background.
Color _colorOf(int color, int k) => CoverPalette.covers[color][1 + k % 4];

List<CoverShape> _mosaic(List<CoverExercise> rows, int sets, int color) {
  final cells = [
    for (var k = 0; k < rows.length; k++)
      for (var j = 0; j < rows[k].sets; j++) (k, j, rows[k].family),
  ];
  final lines = math.max(1, math.sqrt(sets).round());
  final shapes = <CoverShape>[];
  var i = 0;
  for (var y = 0; y < lines; y++) {
    final inLine = sets ~/ lines + (y < sets % lines ? 1 : 0);
    for (var x = 0; x < inLine; x++) {
      final (k, j, family) = cells[i++];
      final (ground, ink) = CoverPalette.tiles[color][k % 4];
      final place =
          'translate(${_f(x * 100 / inLine)} ${_f(y * 100 / lines)}) '
          'scale(${(1 / inLine).toStringAsFixed(4)} '
          '${(1 / lines).toStringAsFixed(4)})';
      shapes
        ..add(CoverShape(_tileGround, fill: ground, transform: place))
        ..add(
          CoverShape(
            _families[family.index],
            fill: ink,
            transform: '$place rotate(${j % 4 * 90} 50 50)',
          ),
        );
    }
  }
  return shapes;
}

String _arc(double radius, double from, double to) {
  String point(double angle) =>
      '${_f(50 + radius * math.sin(angle))} '
      '${_f(50 - radius * math.cos(angle))}';
  final large = to - from > math.pi ? 1 : 0;
  return 'M${point(from)} A${_f(radius)} ${_f(radius)} 0 $large 1 ${point(to)}';
}

List<CoverShape> _rings(List<CoverExercise> rows, int color) {
  final step = 40 / rows.length;
  final width = step * 0.74;
  final shapes = <CoverShape>[];
  for (var k = 0; k < rows.length; k++) {
    final radius = 46 - step * k - width / 2;
    final sets = rows[k].sets;
    final gap = sets > 1 ? math.min(0.5, 3.4 / radius) : 0.0001;
    for (var j = 0; j < sets; j++) {
      final from = j / sets * 2 * math.pi + k * 0.55;
      shapes.add(
        CoverShape(
          _arc(radius, from + gap / 2, from + 2 * math.pi / sets - gap / 2),
          stroke: _colorOf(color, k),
          strokeWidth: width,
          ringRadius: sets > 1 ? null : radius,
        ),
      );
    }
  }
  return shapes;
}

/// Mixes channel by channel, rounded like the prototype.
Color _mix(Color a, Color b, double t) {
  int channel(double from, double to) =>
      (from * 255 * (1 - t) + to * 255 * t).round();
  return Color.fromARGB(
    255,
    channel(a.r, b.r),
    channel(a.g, b.g),
    channel(a.b, b.b),
  );
}

/// The colour of hill [k] of [count], from the most distant to the nearest.
Color _hillColor(int color, int k, int count) {
  final far = CoverPalette.horizonFar[color];
  final near = CoverPalette.horizonNear[color];
  final t = count > 1 ? k / (count - 1) : 0.0;
  final peach = color == CoverColor.peach.index;
  if (count < 2 || !(peach || color == CoverColor.night.index)) {
    return _mix(far, near, t);
  }
  return t < 0.5
      ? _mix(far, CoverPalette.horizonMiddle, 2 * t)
      : _mix(CoverPalette.horizonMiddle, near, 2 * t - 1);
}

List<CoverShape> _horizon(List<CoverExercise> rows, int sets, int color) {
  final sun = 26 + sets * 7 % 48;
  final sunColor = color == CoverColor.steel.index ? 1 : 2;
  final shapes = [
    CoverShape(
      'M${sun - 15} 27 a15 15 0 1 0 30 0 a15 15 0 1 0 -30 0',
      fill: CoverPalette.covers[color][sunColor],
    ),
  ];
  final count = rows.length;
  for (var k = 0; k < count; k++) {
    final peaks = rows[k].sets;
    final y = 50 + k * (44 / count);
    final height = 22 - 10 * k / count;
    final offset = (k * 0.37 + rows[k].firstReps * 0.13) % 1;
    final d = StringBuffer('M-20 101');
    for (var j = -1; j <= peaks + 1; j++) {
      final x = (j + offset) / peaks * 100;
      final up = height * (0.65 + 0.35 * ((j + k * 2 + peaks) % 3) / 2);
      d.write(' L${_f(x)} ${_f(y + 6)} L${_f(x + 50 / peaks)} ${_f(y - up)}');
    }
    d.write(' L130 101 Z');
    shapes.add(CoverShape('$d', fill: _hillColor(color, k, count)));
  }
  return shapes;
}

/// A petal of [length] and half width [b], pointing up from the middle.
String _petal(double length, double b) =>
    'M50 50 C${_f(50 - b * 1.25)} ${_f(50 - length * 0.42)} '
    '${_f(50 - b * 0.95)} ${_f(50 - length)} 50 ${_f(50 - length)} '
    'C${_f(50 + b * 0.95)} ${_f(50 - length)} '
    '${_f(50 + b * 1.25)} ${_f(50 - length * 0.42)} 50 50 Z';

List<CoverShape> _bloom(List<CoverExercise> rows, int color) {
  final width = math.min(21.0, 96 / rows.length);
  return [
    for (final inner in [false, true])
      for (var k = 0; k < rows.length; k++)
        CoverShape(
          _petal(
            math.min(47.0, 27 + rows[k].sets * 4.6) * (inner ? 0.5 : 1),
            width * (inner ? 0.45 : 1),
          ),
          fill: inner ? CoverPalette.covers[color].first : _colorOf(color, k),
          transform: 'rotate(${_f(k * 360 / rows.length + 22)} 50 50)',
        ),
    CoverShape(
      'M43 50 a7 7 0 1 0 14 0 a7 7 0 1 0 -14 0',
      fill: CoverPalette.covers[color][3],
    ),
  ];
}
