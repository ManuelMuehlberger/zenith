import 'dart:math';
import 'dart:ui';

import '../../domain/calendar.dart';
import '../../domain/insights.dart';
import '../../domain/lifted_report.dart';

/// The longer timeframes: a hill of the kg a week, one layer for each group of
/// muscles, and a sun behind it with one ring for each month, quarter or year.
class LiftedHill {
  LiftedHill(
    this.report, {
    required this.width,
    required this.foot,
    required double height,
    required this.sun,
    required this.radius,
  }) {
    final most = [
      for (var step = 0; step < trendSteps; step++)
        report.trend.fold(0.0, (sum, layer) => sum + layer[step]),
    ].fold(0.0, max);
    final running = List.filled(trendSteps, foot);
    _edges.add([...running]);
    for (final layer in report.trend) {
      for (final (step, kg) in layer.indexed) {
        running[step] -= most == 0 ? 0.0 : kg / most * height;
      }
      _edges.add([...running]);
    }
    while (_edges.length <= MountainLayer.values.length) {
      _edges.add([...running]);
    }
    _rings();
  }

  final LiftedReport report;
  final double width;

  /// Where the hill stands.
  final double foot;

  /// The middle of the sun, and how far its rings reach.
  final Offset sun;
  final double radius;

  /// The foot, then the upper edge of each layer, in even steps from left to
  /// right.
  final List<List<double>> _edges = [];
  final List<HillRing> rings = [];

  static const _core = 0.23;

  /// The white middle of the sun.
  double get core => radius * _core;

  /// The upper edge of [layer] at [x], the foot for -1.
  double edgeAt(int layer, double x) {
    final line = _edges[layer + 1];
    final at = (x / width * (trendSteps - 1)).clamp(0.0, trendSteps - 1.0);
    final low = min(at.floor(), trendSteps - 2);
    return lerpDouble(line[low], line[low + 1], at - low)!;
  }

  /// The points of an edge from [left] to [right].
  Iterable<Offset> _line(int layer, double left, double right) sync* {
    yield Offset(left, edgeAt(layer, left));
    final step = width / (trendSteps - 1);
    for (var i = (left / step).floor() + 1; i * step < right; i++) {
      yield Offset(i * step, _edges[layer + 1][i]);
    }
    yield Offset(right, edgeAt(layer, right));
  }

  /// Everything below the upper edge of [layer].
  Path below(int layer) => Path()
    ..addPolygon([
      ..._line(layer, 0, width),
      Offset(width, foot + 1),
      Offset(0, foot + 1),
    ], true);

  /// This hill on the way to [other].
  Path belowOnTheWay(int layer, LiftedHill other, double t) {
    final (own, next) = (_edges[layer + 1], other._edges[layer + 1]);
    return Path()..addPolygon([
      for (var i = 0; i < trendSteps; i++)
        Offset(i / (trendSteps - 1) * width, lerpDouble(own[i], next[i], t)!),
      Offset(width, foot + 1),
      Offset(0, foot + 1),
    ], true);
  }

  int get _days => max(1, daysBetween(report.from, report.today) + 1);

  /// From where to where a period goes along the ground.
  (double, double) span(int index) {
    final period = report.periods[index].period;
    double x(int days) => days / _days * width;
    return (
      x(daysBetween(report.from, period.from)),
      x(daysBetween(report.from, period.to) + 1),
    );
  }

  /// The part of the hill of one period.
  Path band(int index) {
    final (left, right) = span(index);
    final top = MountainLayer.values.length - 1;
    return Path()..addPolygon([
      ..._line(top, left, right),
      Offset(right, foot + 1),
      Offset(left, foot + 1),
    ], true);
  }

  bool onSun(Offset at) =>
      at.dy < edgeAt(MountainLayer.values.length - 1, at.dx) &&
      (at - sun).distance < radius + 8;

  bool inSky(Offset at) =>
      !onSun(at) && at.dy < edgeAt(MountainLayer.values.length - 1, at.dx) - 40;

  int ringAt(Offset at) {
    final far = (at - sun).distance;
    final index = rings.indexWhere((ring) => far < ring.outer + 1);
    return index < 0 ? rings.length - 1 : index;
  }

  int periodAt(double x) {
    for (var i = 0; i < report.periods.length; i++) {
      if (x < span(i).$2) return i;
    }
    return report.periods.length - 1;
  }

  void _rings() {
    final count = report.periods.length;
    if (count == 0) return;
    final gap = min(3.0, radius / count * 0.2);
    final free = radius * (1 - _core) - gap * count;
    var edge = core + gap;
    for (final (index, period) in report.periods.indexed) {
      final share = report.kg == 0 ? 0 : period.kg / report.kg;
      final wide = free * (0.35 / count + 0.65 * share);
      rings.add(
        HillRing(edge, edge + wide, _pieces(index, period.days.length, edge)),
      );
      edge += wide + gap;
    }
  }

  static const _mostPieces = 24;

  /// Uneven pieces like bricks, one for each workout.
  static List<HillPiece> _pieces(int ring, int workouts, double radius) {
    final count = min(workouts, _mostPieces);
    if (count == 0) return const [];
    const sizes = [.62, .42, .8, .33, .95, .55, .7, .48, .88, .36, .6];
    final own = [
      for (var i = 0; i < count; i++) sizes[(i * 3 + ring * 5) % sizes.length],
    ];
    final all = own.fold(0.0, (a, b) => a + b);
    final gap = count == 1 ? 0.0 : min(1.8 / radius, 1 / count);
    // Each ring begins somewhere else, so that no gap runs through all.
    var from = ring * 2.4;
    return [
      for (final (i, size) in own.indexed)
        () {
          final wide = size / all * 2 * pi;
          from += wide;
          return HillPiece(
            from - wide,
            max(0.01, wide - gap),
            const [.18, .5, .78, 1.0][(i * 5 + ring * 3 + i * i) % 4],
          );
        }(),
    ];
  }
}

/// One period of the sun, thin and empty without a workout.
class HillRing {
  const HillRing(this.inner, this.outer, this.pieces);
  final double inner;
  final double outer;
  final List<HillPiece> pieces;
}

class HillPiece {
  const HillPiece(this.start, this.sweep, this.brightness);
  final double start;
  final double sweep;

  /// From the faintest at 0 to the middle of the sun at 1.
  final double brightness;
}
