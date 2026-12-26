import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

import '../../domain/breaks.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/charts/fold.dart';
import '../../ui/charts/scrub.dart';
import 'weight_data.dart';
import 'weight_scene.dart';

/// The body weight over the time that is shown: single days as dots on a thin
/// line, or averages as a strong line in the dust of all days. Another
/// timeframe is a zoom, in which the days gather into the line or spread out.
class HistoryChart extends StatefulWidget {
  const HistoryChart({
    required this.data,
    required this.selected,
    required this.onSelected,
    super.key,
  });
  final WeightData data;

  /// One of the shown points, null for the latest.
  final int? selected;
  final ValueChanged<int?> onSelected;

  @override
  State<HistoryChart> createState() => _HistoryChartState();
}

class _HistoryChartState extends State<HistoryChart>
    with SingleTickerProviderStateMixin {
  late final _zoom = AnimationController(
    vsync: this,
    duration: ZMotion.zoom,
    value: 1,
  );
  late final _smooth = CurvedAnimation(parent: _zoom, curve: ZMotion.glide);
  late WeightScene _to = _sceneOf(widget);
  late WeightScene _from = _to;

  /// How wide the chart was last drawn, which a way that is cut short needs.
  var _width = 0.0;

  static WeightScene _sceneOf(HistoryChart chart) =>
      chart.data.scene(chart.selected);

  @override
  void didUpdateWidget(HistoryChart old) {
    super.didUpdateWidget(old);
    if (old.data == widget.data && old.selected == widget.selected) return;
    final next = _sceneOf(widget);
    // A chosen point follows the finger. All else glides.
    final glides =
        old.data != widget.data &&
        _width > 0 &&
        next.fits(_to) &&
        !ZMotion.calm(context);
    if (glides) {
      _from = WeightBlend(_from, _to, _smooth.value, width: _width).freeze();
      _to = next;
      unawaited(_zoom.forward(from: 0));
    } else {
      _to = next;
      if (!_zoom.isAnimating || !next.fits(_from)) {
        _from = next;
        _zoom.value = 1;
      }
    }
  }

  @override
  void dispose() {
    _smooth.dispose();
    _zoom.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      _width = box.maxWidth;
      return _chart(context, box.minHeight);
    },
  );

  /// As high as [least], where there is room.
  Widget _chart(BuildContext context, double least) {
    final data = widget.data;
    final painter = HistoryPainter(
      from: _from,
      to: _to,
      at: _smooth,
      breaks: data.breaks,
      colors: context.z,
      scaler: MediaQuery.textScalerOf(context),
      least: least,
    );
    return ChartScrub(
      count: data.points.length,
      selected: widget.selected,
      onSelected: widget.onSelected,
      indexAt: (dx, width) => data.pointAt(_to.axis(width).dayAt(dx)),
      describe: (index) => [
        data.amount(data.shown(data.points[index].kg)),
        data.nameOf(index),
        if (data.breakAfter(index) case final rest?)
          'then ${rest.length} without an entry',
      ].join(', '),
      label: 'Past weights, drag to look back',
      focusColor: context.z.onNight,
      child: RepaintBoundary(
        child: CustomPaint(
          painter: painter,
          size: Size(double.infinity, painter.height),
        ),
      ),
    );
  }
}

/// Public so that tests can ask where things are.
// policy: allow-public-api its tests read the geometry.
class HistoryPainter extends CustomPainter {
  HistoryPainter({
    required this.from,
    required this.to,
    required this.at,
    required this.breaks,
    required this.colors,
    required this.scaler,
    double least = 0,
  }) : _plot = math.max(_leastPlot, least - _gap - _labelHeight(scaler)),
       super(repaint: at);

  final WeightScene from;
  final WeightScene to;

  /// How far the way between the two is.
  final Animation<double> at;

  /// The newest last.
  final List<TimeBreak> breaks;
  final ZColors colors;
  final TextScaler scaler;

  /// The height of the lines and dots, with the days below it.
  final double _plot;

  static const _leastPlot = 126.0;
  static const _top = 14.0;
  static const _gap = 6.0;
  static const _chosen = 9.0;
  static const _ring = 3.0;

  static double _labelHeight(TextScaler scaler) => scaler.scale(13) * 16 / 13;

  double get height => _plot + _gap + _labelHeight(scaler);

  WeightHeight heightOf(WeightBlend blend) =>
      WeightHeight(blend.low, blend.high, top: _top, bottom: _plot - 14);

  @override
  void paint(Canvas canvas, Size size) {
    final blend = WeightBlend(from, to, at.value, width: size.width);
    final height = heightOf(blend);
    Offset spot((double, double) day) => spotOf(blend.axis, height, day);
    canvas
      ..save()
      ..clipRect(Rect.fromLTWH(0, 0, size.width, _plot));
    _folds(canvas, blend);
    _lines(canvas, size.width, blend, spot);
    _dots(canvas, size.width, blend, spot);
    canvas.restore();
    final chosen = spot(blend.marker);
    canvas
      ..drawCircle(chosen, _chosen + _ring / 2, Paint()..color = colors.onNight)
      ..drawCircle(chosen, _chosen - _ring / 2, Paint()..color = colors.accent);
    _names(canvas, size.width, blend);
  }

  void _folds(Canvas canvas, WeightBlend blend) {
    final width = blend.axis.width;
    for (final fold in blend.folds(2, _plot - 2)) {
      // It fades where its middle leaves the chart, as its name does.
      final middle = fold.center.dx;
      final seen = (math.min(middle, width - middle) / foldWidth).clamp(
        0.0,
        1.0,
      );
      if (seen == 0) continue;
      paintFold(
        canvas,
        fold,
        stripe: ChartPalette.foldNight.withValues(alpha: seen),
        shade: ChartPalette.foldNightShade.withValues(alpha: seen),
      );
    }
  }

  /// What goes on beyond the shown days fades out at the edges.
  Paint _fading(double width, double alpha) {
    final color = colors.onNight.withValues(alpha: alpha);
    final edge = (DayAxis.inset - _chosen) / width;
    return Paint()
      ..shader = ui.Gradient.linear(
        Offset.zero,
        Offset(width, 0),
        [color.withValues(alpha: 0), color, color, color.withValues(alpha: 0)],
        [0, edge, 1 - edge, 1],
      );
  }

  void _lines(
    Canvas canvas,
    double width,
    WeightBlend blend,
    Offset Function((double, double)) spot,
  ) {
    final paint = _fading(width, blend.lineAlpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = blend.lineWidth
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    final path = Path();
    for (final line in blend.lines()) {
      final first = spot(line.first);
      path.moveTo(first.dx, first.dy);
      for (final day in line) {
        final next = spot(day);
        path.lineTo(next.dx, next.dy);
      }
    }
    canvas.drawPath(path, paint);
  }

  void _dots(
    Canvas canvas,
    double width,
    WeightBlend blend,
    Offset Function((double, double)) spot,
  ) {
    final spots = <Offset>[];
    for (final day in blend.dots) {
      final x = blend.axis.x(day.$1);
      if (x > -_chosen && x < width + _chosen) spots.add(spot(day));
    }
    canvas.drawPoints(
      ui.PointMode.points,
      spots,
      _fading(width, blend.dotAlpha)
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 2 * blend.dotRadius,
    );
  }

  TextPainter _text(String text, double alpha, {bool bold = false}) {
    final color = bold ? colors.onNight : colors.onNightSoft;
    return TextPainter(
      text: TextSpan(
        text: text,
        style: ZText.tiny.copyWith(
          color: color.withValues(alpha: color.a * alpha),
          height: 16 / 13,
          fontVariations: bold ? const [FontVariation('wght', 700)] : null,
        ),
      ),
      textDirection: ui.TextDirection.ltr,
      textScaler: scaler,
    )..layout();
  }

  /// The room between two names, and between a name and the edge.
  static const _air = 10.0;
  static const _side = ZSize.cardPadding;

  /// How long the breaks in sight were, the longest first, and where that
  /// stands.
  List<({String text, double from, double to})> breakNames(WeightBlend blend) {
    final width = blend.axis.width;
    final placed = <({String text, double from, double to})>[];
    final order = [...breaks]..sort((a, b) => b.days - a.days);
    final middles = {
      for (final (index, (start, end)) in blend.axis.breaks.indexed)
        breaks[breaks.length - 1 - index]:
            (blend.axis.x(start) + blend.axis.x(end)) / 2,
    };
    final inSight = [
      for (final rest in order)
        if (middles[rest]! > 0 && middles[rest]! < width) rest,
    ];
    for (final rest in inSight) {
      for (final text in [
        if (inSight.length == 1) '${rest.length} without an entry',
        rest.length,
      ]) {
        final label = _text(text, 1, bold: true);
        final wide = label.width;
        label.dispose();
        if (wide > width * 0.75) continue;
        final double from = (middles[rest]! - wide / 2).clamp(
          _side,
          math.max(_side, width - _side - wide),
        );
        if (placed.any(
          (p) => from < p.to + _air && p.from < from + wide + _air,
        )) {
          continue;
        }
        placed.add((text: text, from: from, to: from + wide));
        break;
      }
    }
    return placed;
  }

  void _names(Canvas canvas, double width, WeightBlend blend) {
    final top = _plot + _gap;
    final breaks = breakNames(blend);
    for (final (:text, :from, to: _) in breaks) {
      _text(text, 1, bold: true)
        ..paint(canvas, Offset(from, top))
        ..dispose();
    }
    // The old names are gone before the new ones come.
    final t = at.value;
    final (scene, alpha) = listEquals(from.names, to.names)
        ? (to, 1.0)
        : t < 0.5
        ? (from, 1 - 2 * t)
        : (to, t >= 1 ? 1.0 : 2 * t - 1);
    var free = width - _side + _air;
    // From the newest, which matters most.
    for (final (:day, :text) in scene.names.reversed) {
      final x = blend.axis.x(day);
      if (x < 0 || x > width) continue;
      final label = _text(text, alpha);
      final double left = (x - label.width / 2).clamp(
        _side,
        math.max(_side, width - _side - label.width),
      );
      final right = left + label.width;
      if (right <= free - _air &&
          breaks.every((b) => right + _air < b.from || left > b.to + _air)) {
        label.paint(canvas, Offset(left, top));
        free = left;
      }
      label.dispose();
    }
  }

  @override
  bool shouldRepaint(HistoryPainter old) =>
      from != old.from ||
      to != old.to ||
      _plot != old._plot ||
      colors != old.colors ||
      scaler != old.scaler;
}
