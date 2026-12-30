import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/breaks.dart';
import '../../domain/calendar.dart';
import '../../domain/insights.dart';
import '../../domain/periods.dart';
import '../../domain/wording.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import 'fold.dart';
import 'scrub.dart';

/// The part from [highlightFrom] on is orange, the rest dark.
///
/// With [axes] there are percent lines on the right and months below, which
/// add to [height]. Without, the line fills the box from its lowest to its
/// highest value. [onDark] draws it white and glowing.
class ZLine extends StatelessWidget {
  const ZLine({
    required this.points,
    required this.highlightFrom,
    this.others = const [],
    this.height = 150,
    this.axes = true,
    required this.semanticLabel,
    this.onDark = false,
    this.until,
    this.trained = const [],
    this.selected,
    this.onSelected,
    this.describe,
    super.key,
  });
  final List<StrengthPoint> points;
  final DateTime highlightFrom;
  final List<List<StrengthPoint>> others;
  final double height;
  final bool axes;
  final String semanticLabel;
  final bool onDark;

  /// The right end of the time axis, usually today. Without it, the last date.
  final DateTime? until;

  /// When anything was done, oldest first. A long time without it is folded:
  /// the line stops before it and starts again after it.
  final List<DateTime> trained;

  /// An index into [points].
  final int? selected;

  /// Set to pick a point by dragging, tapping, keys or screen reader.
  final ValueChanged<int?>? onSelected;

  /// Says one point.
  final String Function(int)? describe;

  @override
  Widget build(BuildContext context) {
    final z = context.z;
    final scaler = MediaQuery.textScalerOf(context);
    final total = axes ? height + _Plot.below(scaler) : height;
    final plot = _Plot(
      points: points,
      others: others,
      height: height,
      axes: axes,
      scaler: scaler,
      until: until,
      trained: trained,
    );
    return ChartScrub(
      count: points.length,
      selected: selected,
      onSelected: onSelected,
      describe: describe,
      label: semanticLabel,
      focusColor: onDark ? z.accent : z.ink,
      indexAt: (dx, width) => plot.nearest(dx, width),
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _LinePainter(
            plot: plot,
            highlightFrom: highlightFrom,
            selected: selected,
            onDark: onDark,
            colors: z,
            tones: context.art.chart,
          ),
          child: SizedBox(height: total, width: double.infinity),
        ),
      ),
    );
  }
}

/// Where dates and values are on the canvas.
class _Plot {
  _Plot({
    required this.points,
    required this.others,
    required this.height,
    required this.axes,
    required this.scaler,
    required DateTime? until,
    required this.trained,
  }) {
    final all = [...points, for (final line in others) ...line];
    if (all.isEmpty) return;
    first = all.map((p) => p.date).reduce((a, b) => a.isBefore(b) ? a : b);
    last = all.map((p) => p.date).reduce((a, b) => a.isAfter(b) ? a : b);
    if (until != null && until.isAfter(last)) last = until;
    final lowest = all.map((p) => p.percent).reduce(math.min);
    final highest = all.map((p) => p.percent).reduce(math.max);
    if (axes) {
      low = lowest < 0 ? (lowest / 20).floor() * 20 : 0;
      high = math.max(20, (highest / 20).ceil() * 20);
    } else {
      low = lowest;
      high = highest;
    }
  }

  final List<StrengthPoint> points;
  final List<List<StrengthPoint>> others;
  final double height;
  final bool axes;
  final TextScaler scaler;
  final List<DateTime> trained;
  DateTime first = DateTime(0);
  DateTime last = DateTime(0);
  double low = 0;
  double high = 0;

  static double _lineHeight(TextScaler scaler) => scaler.scale(13) * 1.25;

  /// The room for the months.
  static double below(TextScaler scaler) => 12 + _lineHeight(scaler);

  /// The room for the percent labels on the right.
  double get gutter => axes ? math.max(50, scaler.scale(13) * 3.2 + 8) : 0;

  /// The width of the line, which a long break folds.
  FoldedAxis axis(double width) => FoldedAxis(
    first,
    last,
    dates: trained,
    width: width - gutter,
    fold: foldWidth,
    least: 2,
    newest: 16,
  );

  double x(DateTime date, double width) {
    final span = daysBetween(first, last);
    final wide = width - gutter;
    if (span == 0) return wide;
    final folded = axis(width);
    return folded.folds.isEmpty
        ? wide * daysBetween(first, date) / span
        : folded.placeOf(date);
  }

  double y(double percent) => high == low
      ? height / 2
      : height - (percent - low) / (high - low) * height;

  Offset at(StrengthPoint point, double width) =>
      Offset(x(point.date, width), y(point.percent));

  int nearest(double dx, double width) {
    var best = 0;
    var distance = double.infinity;
    for (final (index, point) in points.indexed) {
      final away = (x(point.date, width) - dx).abs();
      if (away < distance) {
        best = index;
        distance = away;
      }
    }
    return best;
  }

  /// The points from [from] on. The line starts there with the value it had.
  List<StrengthPoint> since(DateTime from) {
    final before = points.where((p) => !p.date.isAfter(from));
    final after = points.where((p) => p.date.isAfter(from));
    return [
      if (before.isNotEmpty)
        StrengthPoint(
          date: from.isBefore(first) ? first : from,
          percent: before.last.percent,
        ),
      ...after,
    ];
  }

  /// Three steps of 20 or more, never more.
  List<double> get gridValues {
    final step = math.max(high > 60 ? 40 : 20, (high / 60).ceil() * 20);
    return [
      if (low < 0) low,
      for (var value = 0; value <= high; value += step) value.toDouble(),
    ];
  }

  bool samePoints(_Plot old) =>
      _same(points, old.points) &&
      others.length == old.others.length &&
      Iterable.generate(
        others.length,
      ).every((i) => _same(others[i], old.others[i]));

  static bool _same(List<StrengthPoint> a, List<StrengthPoint> b) => listEquals(
    [for (final p in a) (p.date, p.percent)],
    [for (final p in b) (p.date, p.percent)],
  );
}

class _LinePainter extends CustomPainter {
  _LinePainter({
    required this.plot,
    required this.highlightFrom,
    required this.selected,
    required this.onDark,
    required this.colors,
    required this.tones,
  });
  final _Plot plot;
  final DateTime highlightFrom;
  final int? selected;
  final bool onDark;
  final ZColors colors;
  final ChartTones tones;

  Paint _stroke(Color color, double width) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round
    ..color = color;

  /// It stops before a long break and starts again after it.
  Path _path(List<StrengthPoint> line, double width) {
    final folds = plot.axis(width).folds;
    final path = Path();
    StrengthPoint? last;
    for (final point in line) {
      // The value a timeframe starts with is no workout.
      if (folds.any((fold) => fold.rest.holds(point.date))) continue;
      final at = plot.at(point, width);
      final before = last?.date;
      final joined =
          before != null &&
          !folds.any(
            (fold) =>
                before.isBefore(fold.rest.to) &&
                point.date.isAfter(fold.rest.from),
          );
      if (joined) {
        path.lineTo(at.dx, at.dy);
      } else {
        path.moveTo(at.dx, at.dy);
        // A workout between two breaks is a dot.
        if (folds.isNotEmpty) path.lineTo(at.dx, at.dy);
      }
      last = point;
    }
    return path;
  }

  /// Each long break folded between the heights of the line on both sides.
  void _folds(Canvas canvas, double width) {
    for (final (:rest, :from, :to, open: _) in plot.axis(width).folds) {
      final before = plot.points
          .where((p) => !p.date.isAfter(rest.from) || rest.holds(p.date))
          .lastOrNull;
      final after = plot.points
          .where((p) => !p.date.isBefore(rest.to))
          .firstOrNull;
      double edge(StrengthPoint? point) =>
          math.min(plot.y(point!.percent), plot.height - foldLeast);
      final left = edge(before ?? after);
      final right = edge(after ?? before);
      paintFold(
        canvas,
        Rect.fromLTRB(from, math.min(left, right), to, plot.height),
        from: left,
        to: right,
        stripe: onDark ? ChartPalette.foldLine : colors.line,
        shade: onDark ? ChartPalette.foldLineShade : colors.dashed,
      );
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final points = plot.points;
    if (points.isEmpty) return;
    final width = size.width;
    if (plot.axes) _axes(canvas, width);
    _folds(canvas, width);
    for (final other in plot.others) {
      canvas.drawPath(
        _path(other, width),
        _stroke(tones.usual, 2)..strokeCap = StrokeCap.butt,
      );
    }
    onDark ? _glowing(canvas, width) : _split(canvas, width);
    if (selected case final index? when index < points.length) {
      final at = plot.at(points[index], width);
      canvas.drawLine(
        Offset(at.dx, 0),
        Offset(at.dx, plot.height),
        _stroke(onDark ? colors.onNightSoft : colors.dashed, 1),
      );
      _dot(canvas, at);
    } else {
      _dot(canvas, plot.at(points.last, width));
    }
  }

  void _glowing(Canvas canvas, double width) {
    final path = _path(plot.points, width);
    canvas
      ..drawPath(
        path,
        _stroke(ChartPalette.lineGlow, 3)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      )
      ..drawPath(path, _stroke(colors.onNight, 3));
  }

  void _split(Canvas canvas, double width) {
    canvas.drawPath(_path(plot.points, width), _stroke(tones.bar, 3));
    final lit = plot.since(highlightFrom);
    if (lit.length > 1) {
      canvas.drawPath(_path(lit, width), _stroke(colors.accent, 3));
    }
  }

  void _dot(Canvas canvas, Offset at) {
    if (onDark) {
      canvas.drawCircle(
        at,
        6,
        Paint()
          ..color = ChartPalette.todayGlow
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      );
    }
    final radius = plot.axes ? 7.0 : 6.0;
    canvas.drawCircle(at, radius, Paint()..color = colors.accent);
    if (plot.axes) {
      canvas.drawCircle(at, radius, _stroke(colors.card, 2.5));
    }
  }

  TextPainter _text(String text) => TextPainter(
    text: TextSpan(
      text: text,
      style: ZText.tiny.copyWith(color: colors.inkSoft),
    ),
    textDirection: ui.TextDirection.ltr,
    textScaler: plot.scaler,
  )..layout();

  void _axes(Canvas canvas, double width) {
    final line = Paint()..color = colors.line;
    for (final value in plot.gridValues) {
      final y = plot.y(value);
      canvas.drawRect(Rect.fromLTWH(0, y, width - plot.gutter + 4, 1), line);
      final label = _text('${value > 0 ? '+' : ''}${numberText(value)}%');
      label.paint(canvas, Offset(width - label.width, y - label.height / 2));
      label.dispose();
    }
    _months(canvas, width);
  }

  /// Longer than this, months would pile up and the years are named.
  static const _mostMonths = 18;

  void _months(Canvas canvas, double width) {
    var free = 0.0;
    final years = monthsSpanned(plot.first, plot.last) > _mostMonths ? 12 : 1;
    var month = years == 1
        ? DateTime(plot.first.year, plot.first.month + 1)
        : DateTime(plot.first.year + 1);
    for (
      ;
      !month.isAfter(plot.last);
      month = DateTime(month.year, month.month + years)
    ) {
      final x = plot.x(month, width);
      if (daysBetween(plot.first, month) <= 3 || x < free) continue;
      if (plot.axis(width).folds.any((f) => f.rest.holds(month))) continue;
      // The short month, as the wording writes it in a date.
      final label = _text(
        years == 1
            ? dayText(month, DateTime(month.year, 12, 31)).split(' ').last
            : '${month.year}',
      );
      if (x + label.width <= width) {
        label.paint(canvas, Offset(x, plot.height + 12));
        free = x + label.width + 8;
      }
      label.dispose();
    }
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      !plot.samePoints(old.plot) ||
      plot.last != old.plot.last ||
      !listEquals(plot.trained, old.plot.trained) ||
      plot.height != old.plot.height ||
      plot.axes != old.plot.axes ||
      plot.scaler != old.plot.scaler ||
      highlightFrom != old.highlightFrom ||
      selected != old.selected ||
      onDark != old.onDark ||
      colors != old.colors ||
      tones != old.tones;
}
