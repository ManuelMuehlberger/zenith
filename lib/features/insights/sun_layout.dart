import 'dart:math';
import 'dart:ui';

import '../../domain/calendar.dart';
import '../../domain/insights.dart';
import '../../theme/palettes.dart';

/// Where everything of the sun and the mountain is, for one width. Computed
/// once for each change, the painter only draws it.
///
/// The design is 366 wide, everything grows and shrinks with the width.
// policy: allow-public-api the card, its painter and their tests.
class SunLayout {
  SunLayout(this.report, this.width, {this.extra = 0}) {
    if (report.first == null) return;
    _rings();
    _ridges();
  }

  final LifetimeReport report;
  final double width;

  /// More sky above, for the words.
  final double extra;

  static const designWidth = 366.0;

  /// The height of the sky with the mountain, in the design.
  static const designHeight = 264.0;
  static const _hill = 150.0;

  /// The least height between the top and the mountain at a card's [width].
  static double sky(double width) =>
      (designHeight - _hill) * width / designWidth;

  double get scale => width / designWidth;

  /// The foot of the mountain, a whole pixel.
  double get height => (designHeight * scale + extra).roundToDouble();

  /// The middle of the sun, which rises in the bottom left corner.
  Offset get centre => Offset(0, height);

  /// The radius of the white middle of the sun.
  double core = 0;

  /// The rings, the oldest inside.
  final List<SunRing> rings = [];

  /// For each layer of the mountain its upper edge, from left to right.
  final List<List<Offset>> ridges = [];

  double _radius = 0;

  /// The sun never reaches further than this from its middle.
  double get radius => _radius;

  DateTime get _start => daysBefore(report.first!, 1);
  late final int _span = daysBetween(_start, report.periods.last.to);

  double x(DateTime day) => daysBetween(_start, day) / _span * width;

  void _rings() {
    final periods = report.periods;
    final count = periods.length;
    final last = periods.last.to;
    final first = report.first!;
    final months = (last.year - first.year) * 12 + last.month - first.month + 1;
    // Sun and hill grow with the history.
    final inner = (34 + 20 * exp(-months / 3)) * scale;
    final outer = min(
      inner + count * 24 * scale,
      (34 + 202 * (1 - 0.7 * exp(-months / 12))) * scale,
    );
    final gap = min(2.2 * scale, (outer - inner) / count * 0.24);
    final free = outer - inner - gap * count;
    final sets = periods.fold(0, (sum, period) => sum + period.sets);
    core = inner - 2.5 * scale;
    var edge = inner;
    for (final period in periods) {
      // Every ring has some width, the rest goes by its share of sets.
      final share = sets == 0 ? 1 / count : period.sets / sets;
      final ringWidth = free * (0.35 / count + 0.65 * share);
      final ring = SunRing(
        radius: edge + ringWidth / 2,
        width: period.pieces.isEmpty ? scale : ringWidth,
        empty: period.pieces.isEmpty,
        edge: edge += ringWidth + gap,
      );
      _pieces(ring, period.pieces, gap);
      rings.add(ring);
    }
    _radius = outer;
  }

  /// A quarter circle from straight up to straight right, shared by the sets.
  /// A period without a workout is one thin line.
  void _pieces(SunRing ring, List<SunPiece> pieces, double gap) {
    const quarter = pi / 2;
    if (pieces.isEmpty) {
      ring.arcs.add(const SunArc(-quarter, quarter, SunPalette.light));
      return;
    }
    // A workout without sets still has its piece.
    final total = pieces.fold(0, (sum, piece) => sum + max(1, piece.sets));
    final between = gap / ring.radius;
    var start = -quarter;
    for (final (index, piece) in pieces.indexed) {
      final end = start + max(1, piece.sets) / total * quarter;
      final from = index == 0 ? start : start + between / 2;
      final to = index == pieces.length - 1 ? end : end - between / 2;
      ring.arcs.add(SunArc(from, max(0.001, to - from), toneOf(piece.day)));
      start = end;
    }
  }

  /// Four light tones, which only depend on the date.
  static Color toneOf(DateTime day) {
    final step = ((day.month + 12) * 7 + day.day * 5) % 4;
    return Color.lerp(
      SunPalette.faint,
      SunPalette.light,
      0.15 + 0.85 * step / 3,
    )!;
  }

  double _yOf(double total) {
    final points = report.points;
    final days = daysBetween(report.first!, report.periods.last.to);
    final grown = 0.35 + 0.65 * (1 - exp(-days / 60));
    return height - total / points.last.totals.last * _hill * grown * scale;
  }

  void _ridges() {
    for (final layer in MountainLayer.values) {
      final line = [Offset(0, height)];
      var column = -1;
      for (final point in report.points) {
        final at = Offset(x(point.day), _yOf(point.totals[layer.index]));
        // Years of workouts need no more than one corner a pixel.
        if (at.dx.floor() == column) {
          line.last = at;
        } else {
          line.add(at);
          column = at.dx.floor();
        }
      }
      line.add(Offset(width, line.last.dy));
      ridges.add(line);
    }
  }

  /// The upper edge of [layer] at [dx], or the foot below the lowest one.
  double edgeAt(double dx, int layer) {
    if (layer < 0) return height;
    final line = ridges[layer];
    var low = 0;
    var high = line.length - 1;
    while (high - low > 1) {
      final middle = (low + high) >> 1;
      line[middle].dx <= dx ? low = middle : high = middle;
    }
    final (a, b) = (line[low], line[high]);
    if (b.dx <= a.dx) return b.dy;
    return a.dy + (b.dy - a.dy) * ((dx - a.dx) / (b.dx - a.dx)).clamp(0, 1);
  }

  Path layerPath(int layer) =>
      Path()..addPolygon([...ridges[layer], Offset(width, height)], true);

  /// The part of the mountain that grew in the period [index], from its foot.
  Path band(int index) {
    final period = report.periods[index];
    final right = max(5 * scale, x(period.to));
    final left = min(
      right - 5 * scale,
      max(0.0, x(daysBefore(period.from, 1))),
    );
    final top = MountainLayer.values.length - 1;
    return Path()..addPolygon([
      Offset(left, height),
      Offset(left, edgeAt(left, top)),
      for (final point in ridges[top])
        if (point.dx > left && point.dx < right) point,
      Offset(right, edgeAt(right, top)),
      Offset(right, height),
    ], true);
  }

  /// Whether [at] is on the sun and not on the mountain before it.
  bool onSun(Offset at) =>
      at.dy < edgeAt(at.dx, MountainLayer.values.length - 1) &&
      (at - centre).distance < radius + 8 * scale;

  /// Whether [at] is in the empty sky, well above the mountain.
  bool inSky(Offset at) =>
      !onSun(at) &&
      at.dy < edgeAt(at.dx, MountainLayer.values.length - 1) - 40 * scale;

  /// The period of the ring under [at].
  int ringAt(Offset at) {
    final distance = (at - centre).distance;
    final index = rings.indexWhere((ring) => distance < ring.edge);
    return index < 0 ? rings.length - 1 : index;
  }

  /// The period of the mountain at [dx].
  int periodAt(double dx) {
    final days = (dx / width * _span).round();
    final index = report.periods.indexWhere(
      (period) => days <= daysBetween(_start, period.to),
    );
    return index < 0 ? report.periods.length - 1 : index;
  }
}

/// One period: a ring around the middle of the sun.
class SunRing {
  SunRing({
    required this.radius,
    required this.width,
    required this.edge,
    this.empty = false,
  });

  /// Without a workout: one thin line, which does not light up.
  final bool empty;

  /// To the middle of the line.
  final double radius;
  final double width;

  /// Where the next ring begins, for touches.
  final double edge;
  final List<SunArc> arcs = [];
}

/// Angles as a canvas counts them.
class SunArc {
  const SunArc(this.start, this.sweep, this.color);
  final double start;
  final double sweep;
  final Color color;
}
