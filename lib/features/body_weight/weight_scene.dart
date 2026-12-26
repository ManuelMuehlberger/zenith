import 'dart:math' as math;
import 'dart:ui' show Offset, Rect, lerpDouble;

import 'package:flutter/foundation.dart';

import '../../ui/charts/fold.dart';

/// Where each day stands across the chart. Days are counted from today, which
/// is 0, so that all others are negative. A long time without an entry is as
/// wide as [gap] days.
// policy: allow-public-api its tests read the geometry.
class DayAxis {
  const DayAxis({
    required this.breaks,
    required this.gap,
    required this.from,
    required this.to,
    required this.width,
  });

  /// The first and last day of each break, the newest first.
  final List<(double, double)> breaks;
  final double gap;

  /// Both edges, in days without the breaks.
  final double from;
  final double to;
  final double width;

  /// The room for a dot at both edges.
  static const inset = 26.0;

  static double place(double day, List<(double, double)> breaks, double gap) {
    var at = day;
    for (final (start, end) in breaks) {
      final left = ((end - day) / (end - start)).clamp(0.0, 1.0);
      at += left * (end - start - gap);
    }
    return at;
  }

  double get perDay => (width - 2 * inset) / (to - from);

  double x(double day) => inset + (place(day, breaks, gap) - from) * perDay;

  double dayAt(double x) {
    final at = from + (x - inset) / perDay;
    var folded = 0.0;
    for (final (start, end) in breaks) {
      final more = end - start - gap;
      if (at >= end + folded) return at - folded;
      if (at > start + folded + more) {
        return end - (end + folded - at) / gap * (end - start);
      }
      folded += more;
    }
    return at - folded;
  }

  /// A smooth zoom from [a] to [b]: at each moment it grows by the same share,
  /// around the one day that stands still.
  static DayAxis lerp(DayAxis a, DayAxis b, double t) {
    final (wideA, wideB) = (a.to - a.from, b.to - b.from);
    final wide = wideA * math.pow(wideB / wideA, t);
    final double from;
    if ((wideB - wideA).abs() < 1e-3) {
      from = lerpDouble(a.from, b.from, t)!;
    } else {
      final still = (a.from * wideB - b.from * wideA) / (wideB - wideA);
      from = still - (still - a.from) * wide / wideA;
    }
    return DayAxis(
      breaks: b.breaks,
      gap: a.gap * math.pow(b.gap / a.gap, t),
      from: from,
      to: from + wide,
      width: b.width,
    );
  }
}

/// A line without a break: straight from day to day, or a smooth curve through
/// averages that never goes beyond them.
class _Line {
  _Line(this.days, this.kg, {required this.smooth});
  final List<double> days;
  final List<double> kg;
  final bool smooth;

  late final List<double> _slopes = _slopesOf();

  /// Monotone cubic interpolation, after Fritsch and Carlson.
  List<double> _slopesOf() {
    final n = days.length;
    final rises = [
      for (var i = 0; i + 1 < n; i++)
        (kg[i + 1] - kg[i]) / (days[i + 1] - days[i]),
    ];
    return [
      for (var i = 0; i < n; i++)
        if (i == 0)
          rises.first
        else if (i == n - 1)
          rises.last
        else if (rises[i - 1] * rises[i] <= 0)
          0.0
        else
          2 / (1 / rises[i - 1] + 1 / rises[i]),
    ];
  }

  double at(double day) {
    if (day <= days.first) return kg.first;
    if (day >= days.last) return kg.last;
    var (low, high) = (0, days.length - 1);
    while (high - low > 1) {
      final mid = (low + high) ~/ 2;
      if (days[mid] <= day) {
        low = mid;
      } else {
        high = mid;
      }
    }
    final wide = days[high] - days[low];
    final t = (day - days[low]) / wide;
    if (!smooth) return kg[low] + (kg[high] - kg[low]) * t;
    final (t2, t3) = (t * t, t * t * t);
    return (2 * t3 - 3 * t2 + 1) * kg[low] +
        (t3 - 2 * t2 + t) * wide * _slopes[low] +
        (3 * t2 - 2 * t3) * kg[high] +
        (t3 - t2) * wide * _slopes[high];
  }
}

/// How the days and the line look: a line of days is thin with large dots, one
/// of averages is strong with the days as dust around it.
@immutable
class _Look {
  const _Look(this.dot, this.dotAlpha, this.line, this.lineAlpha);
  final double dot;
  final double dotAlpha;
  final double line;
  final double lineAlpha;

  static _Look lerp(_Look a, _Look b, double t) => _Look(
    lerpDouble(a.dot, b.dot, t)!,
    lerpDouble(a.dotAlpha, b.dotAlpha, t)!,
    lerpDouble(a.line, b.line, t)!,
    lerpDouble(a.lineAlpha, b.lineAlpha, t)!,
  );
}

/// A name below the chart, in the middle of [day].
typedef DayName = ({double day, String text});

/// What the chart shows of one timeframe.
class WeightScene {
  WeightScene({
    required this.from,
    required this.to,
    required this.entries,
    required List<List<(double, double)>> lines,
    required this.single,
    required this.breaks,
    required this.names,
    required this.marker,
  }) : _axis = null,
       _lines = [
         for (final line in lines)
           _Line(
             [for (final (day, _) in line) day],
             [for (final (_, kg) in line) kg],
             smooth: !single,
           ),
       ],
       _look = single
           ? const _Look(5, 1, 2, 0.45)
           : lines.fold(0, (sum, line) => sum + line.length) > _fewPoints
           ? const _Look(1.6, 0.4, 5, 1)
           : const _Look(2, 0.5, 5, 1) {
    final shown = [
      for (final (day, kg) in entries)
        if (day >= from && day <= to) kg,
    ];
    if (shown.isEmpty) shown.add(marker.$2);
    low = shown.reduce(math.min);
    high = shown.reduce(math.max);
  }

  WeightScene._frozen({
    required WeightScene of,
    required List<_Line> lines,
    required _Look look,
    required this.low,
    required this.high,
    required this.marker,
    required DayAxis axis,
  }) : _axis = axis,
       from = of.from,
       to = of.to,
       entries = of.entries,
       single = of.single,
       breaks = of.breaks,
       names = of.names,
       _lines = lines,
       _look = look;

  static const _fewPoints = 14;

  /// The first and last day.
  final double from;
  final double to;

  /// All days with their weight, oldest first, also those outside.
  final List<(double, double)> entries;

  /// Whether the points are single days.
  final bool single;
  final List<(double, double)> breaks;
  final List<DayName> names;

  /// The chosen point.
  final (double, double) marker;

  late final double low;
  late final double high;
  final List<_Line> _lines;
  final _Look _look;

  /// Where a zoom that was cut short had come to.
  final DayAxis? _axis;

  late final Map<double, double> _kgOn = {
    for (final (day, kg) in entries) day: kg,
  };

  /// Less than this many days are not spread over the whole width.
  static const _leastDays = 6.0;

  DayAxis axis(double width) {
    if (_axis case final axis? when axis.width == width) return axis;
    final inside = [
      for (final (start, end) in breaks)
        if (start >= from && end <= to) end - start,
    ];
    final days = math.max(
      _leastDays,
      to - from - inside.fold(0, (sum, days) => sum + days),
    );
    final room = width - 2 * DayAxis.inset;
    final fold = inside.isEmpty
        ? foldWidth + 2 * foldMargin
        : math.min(foldWidth + 2 * foldMargin, room * 0.45 / inside.length);
    final gap = fold / ((room - fold * inside.length) / days);
    final end = DayAxis.place(to, breaks, gap);
    return DayAxis(
      breaks: breaks,
      gap: gap,
      from: end - days - gap * inside.length,
      to: end,
      width: width,
    );
  }

  /// The air on both sides of a fold, for the dots beside it.
  static const foldMargin = 10.0;

  /// Whether one can turn into the other: both have the same breaks.
  bool fits(WeightScene other) =>
      _lines.length == other._lines.length && listEquals(breaks, other.breaks);
}

/// The way from one scene to another, at [t]. Everything in it is a smooth
/// function of [t]: the zoom, the height, the line, and the look.
class WeightBlend {
  WeightBlend(this.a, this.b, this.t, {required double width})
    : axis = t >= 1
          ? b.axis(width)
          : DayAxis.lerp(a.axis(width), b.axis(width), t),
      _look = _Look.lerp(a._look, b._look, t),
      low = lerpDouble(a.low, b.low, t)!,
      high = lerpDouble(a.high, b.high, t)!;

  final WeightScene a;
  final WeightScene b;
  final double t;
  final DayAxis axis;
  final double low;
  final double high;
  final _Look _look;

  double get dotRadius => _look.dot;
  double get dotAlpha => _look.dotAlpha;
  double get lineWidth => _look.line;
  double get lineAlpha => _look.lineAlpha;

  double _mix(double from, double to) => from + (to - from) * t;

  double _kg(int line, double day) => t >= 1
      ? b._lines[line].at(day)
      : _mix(a._lines[line].at(day), b._lines[line].at(day));

  /// The days with their weight. A day that is new comes out of the line.
  Iterable<(double, double)> get dots sync* {
    for (final (day, kg) in b.entries) {
      if (t >= 1) {
        yield (day, kg);
        continue;
      }
      yield (day, _mix(a._kgOn[day] ?? a._nearest(day), kg));
    }
  }

  /// The visible part of each line, close enough to look smooth and with every
  /// corner in it.
  List<List<(double, double)>> lines({double step = 1.5}) {
    final (left, right) = (axis.dayAt(-4), axis.dayAt(axis.width + 4));
    final result = <List<(double, double)>>[];
    for (final (index, line) in b._lines.indexed) {
      final old = a._lines[index];
      final from = math.max(left, _mix(old.days.first, line.days.first));
      final to = math.min(right, _mix(old.days.last, line.days.last));
      if (from > to) continue;
      final parts = ((to - from) * axis.perDay / step).ceil();
      final days = <double>[
        for (var i = 0; i <= parts; i++)
          parts == 0 ? from : from + (to - from) * i / parts,
        for (final corners in [if (t < 1) old, line])
          if (!corners.smooth)
            for (final day in corners.days)
              if (day > from && day < to) day,
      ]..sort();
      result.add([for (final day in days) (day, _kg(index, day))]);
    }
    return result;
  }

  /// The chosen point, which slides along the line.
  (double, double) get marker {
    if (t >= 1) return b.marker;
    final day = _mix(a.marker.$1, b.marker.$1);
    // From a corner to an average it would leave the line in between.
    final along = [
      for (final (index, line) in b._lines.indexed)
        if (day >= _mix(a._lines[index].days.first, line.days.first) &&
            day <= _mix(a._lines[index].days.last, line.days.last))
          _kg(index, day),
    ].firstOrNull;
    return (day, along ?? _mix(a.marker.$2, b.marker.$2));
  }

  /// The folds, one for each break that is in sight.
  List<Rect> folds(double top, double bottom) => [
    for (final (start, end) in axis.breaks)
      if (axis.x(end) > 0 && axis.x(start) < axis.width)
        Rect.fromLTRB(
          math.min(axis.x(start) + WeightScene.foldMargin, _middle(start, end)),
          top,
          math.max(axis.x(end) - WeightScene.foldMargin, _middle(start, end)),
          bottom,
        ),
  ];

  double _middle(double start, double end) => (axis.x(start) + axis.x(end)) / 2;

  /// This moment as a scene of its own, for when another way begins here.
  WeightScene freeze() {
    if (t >= 1) return b;
    final (left, right) = (axis.dayAt(0), axis.dayAt(axis.width));
    return WeightScene._frozen(
      of: b,
      low: low,
      high: high,
      look: _look,
      marker: marker,
      axis: axis,
      lines: [
        for (final (index, line) in b._lines.indexed)
          _frozen(
            index,
            _mix(a._lines[index].days.first, line.days.first),
            _mix(a._lines[index].days.last, line.days.last),
            left,
            right,
          ),
      ],
    );
  }

  static const _samples = 240;

  _Line _frozen(int index, double first, double last, double from, double to) {
    final (start, end) = (math.max(first, from), math.min(last, to));
    final days = {
      first,
      if (start < end)
        for (var i = 0; i <= _samples; i++)
          start + (end - start) * i / _samples,
      last,
    }.toList()..sort();
    return _Line(days, [
      for (final day in days) _kg(index, day),
    ], smooth: false);
  }
}

extension on WeightScene {
  /// What the lines show on [day], on a day between two of them the closer end.
  double _nearest(double day) {
    double off(_Line line) =>
        math.max(0, math.max(line.days.first - day, day - line.days.last));
    return _lines.reduce((a, b) => off(b) < off(a) ? b : a).at(day);
  }
}

/// The height of a weight in the chart.
class WeightHeight {
  WeightHeight(
    double low,
    double high, {
    required this.top,
    required this.bottom,
  })
    // A high chart would make a mountain of a few hundred grams.
    : _middle = (low + high) / 2,
       _perKg =
           (bottom - top) / math.max(high - low, (bottom - top) / _steepest);

  /// The most height for one kg.
  static const _steepest = 220.0;
  final double top;
  final double bottom;
  final double _middle;
  final double _perKg;

  double y(double kg) => (top + bottom) / 2 - (kg - _middle) * _perKg;
}

/// A spot of the chart.
Offset spotOf(DayAxis axis, WeightHeight height, (double, double) at) =>
    Offset(axis.x(at.$1), height.y(at.$2));
