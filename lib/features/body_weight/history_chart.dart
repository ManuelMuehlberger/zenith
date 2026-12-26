import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../domain/periods.dart';
import '../../domain/wording.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/charts/fold.dart';
import '../../ui/charts/scrub.dart';
import 'weight_data.dart';

/// All entries, evenly spaced, with those before the timeframe grey and the
/// chosen one orange. A long time without one is folded.
class HistoryChart extends StatelessWidget {
  const HistoryChart({
    required this.data,
    required this.selected,
    required this.onSelected,
    super.key,
  });
  final WeightData data;
  final int? selected;
  final ValueChanged<int?> onSelected;

  @override
  Widget build(BuildContext context) =>
      LayoutBuilder(builder: (context, box) => _chart(context, box.minHeight));

  /// As high as [least], where there is room.
  Widget _chart(BuildContext context, double least) {
    final z = context.z;
    final scaler = MediaQuery.textScalerOf(context);
    final painter = HistoryPainter(
      data: data,
      selected: selected ?? data.values.length - 1,
      colors: z,
      tones: context.art.chart,
      scaler: scaler,
      least: least,
    );
    return ChartScrub(
      count: data.values.length,
      selected: selected,
      onSelected: onSelected,
      indexAt: painter.indexAt,
      describe: (index) => [
        data.amount(data.values[index]),
        data.dayOf(index),
        for (final rest in data.breaks)
          if (rest.after == index) 'then ${rest.length} without an entry',
      ].join(', '),
      label: 'Past weights, drag to look back',
      focusColor: z.ink,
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
    required this.data,
    required this.selected,
    required this.colors,
    required this.tones,
    required this.scaler,
    double least = 0,
  }) : _plot = math.max(_leastPlot, least - _monthGap - _labelHeight(scaler)) {
    final low = data.values.reduce(math.min);
    final high = data.values.reduce(math.max);
    // A high graph would make a mountain of a few hundred grams.
    final steepest = _steepest / weightIn(1, data.unit);
    final more = math.max(0.0, (_bottom - _top) / steepest - (high - low)) / 2;
    _low = low - more;
    _high = high + more;
  }

  final WeightData data;
  final int selected;
  final ZColors colors;
  final ChartTones tones;
  final TextScaler scaler;

  /// What the lines and dots reach from and to.
  late final double _low;
  late final double _high;

  /// The most height for one kg.
  static const _steepest = 220.0;

  /// The height of the lines and dots, with the months below it.
  final double _plot;

  static const _leastPlot = 126.0;
  static const _top = 12.0;
  static const _monthGap = 4.0;
  double get _bottom => _plot - 10;
  double get _months => _plot + _monthGap;
  static const _gutter = 44.0;

  /// Closer together than this, dots would be one smear, and only the line and
  /// the chosen dot are drawn.
  static const _dotSpacing = 9.0;

  static double _labelHeight(TextScaler scaler) => scaler.scale(13) * 16 / 13;

  double get height => _months + _labelHeight(scaler);

  /// The room for the lines and dots, left of the labels.
  double plotWidth(double width) =>
      width - math.max(_gutter, scaler.scale(13) * 3.4);

  double _foldWidth(double width) => data.breaks.isEmpty
      ? 0
      : math.min(foldWidth, plotWidth(width) * 0.45 / data.breaks.length);

  /// The room of one entry.
  double _slot(double width) =>
      (plotWidth(width) - _foldWidth(width) * data.breaks.length) /
      data.values.length;

  double x(int index, double width) =>
      _slot(width) * (index + 0.5) +
      _foldWidth(width) *
          data.breaks.where((rest) => rest.after < index).length;

  /// The folds, one for each break.
  List<Rect> folds(double width) => [
    for (final (index, rest) in data.breaks.indexed)
      Rect.fromLTWH(
        _slot(width) * (rest.after + 1) + _foldWidth(width) * index,
        _foldTop,
        _foldWidth(width),
        _plot - 2 - _foldTop,
      ),
  ];

  static const _foldTop = 2.0;

  double y(double value) =>
      _bottom - (value - _low) / (_high - _low) * (_bottom - _top);

  bool hasDots(double width) => _slot(width) >= _dotSpacing;

  /// The entry at [dx], on a fold the one closer to it.
  int indexAt(double dx, double width) {
    var left = dx;
    for (final fold in folds(width)) {
      if (dx > fold.right) {
        left -= fold.width;
      } else if (dx > fold.left) {
        left -= dx - fold.left + (dx < fold.center.dx ? 0.001 : -0.001);
      }
    }
    return (left / _slot(width)).floor().clamp(0, data.values.length - 1);
  }

  /// Whole numbers, three lines or so.
  List<int> get gridValues {
    final step = math.max(1, ((_high - _low) / 3).ceil());
    return [for (var value = _low.ceil(); value <= _high; value += step) value];
  }

  /// Longer than this, months would pile up and the years are named.
  static const _mostMonths = 18;

  bool get namesYears =>
      monthsSpanned(data.entries.first.date, data.entries.last.date) >
      _mostMonths;

  /// The first entry of each month, or year, three of them at most.
  List<int> get monthStarts {
    final entries = data.entries;
    final years = namesYears;
    bool startsSpan(int i) =>
        entries[i].date.year != entries[i - 1].date.year ||
        (!years && entries[i].date.month != entries[i - 1].date.month);
    final starts = [
      for (var i = 0; i < entries.length; i++)
        if (i == 0 || startsSpan(i)) i,
    ];
    if (starts.length <= 3) return starts;
    return [starts.first, starts[starts.length ~/ 2], starts.last];
  }

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    _grid(canvas, width);
    _folds(canvas, width);
    final chosen = Offset(x(selected, width), y(data.values[selected]));
    canvas.drawLine(
      chosen,
      Offset(chosen.dx, _plot - 2),
      Paint()
        ..strokeWidth = 1.5
        ..color = colors.accent,
    );
    _line(canvas, width);
    if (hasDots(width)) {
      for (var i = 0; i < data.values.length; i++) {
        if (i == selected) continue;
        _dot(
          canvas,
          Offset(x(i, width), y(data.values[i])),
          i < data.firstRecent ? tones.usual : tones.bar,
        );
      }
    }
    _dot(canvas, chosen, colors.accent);
    _monthLabels(canvas, width);
  }

  void _folds(Canvas canvas, double width) {
    for (final fold in folds(width)) {
      canvas.drawRect(fold, Paint()..color = colors.card);
      paintFold(
        canvas,
        fold,
        stripe: tones.foldLight,
        shade: tones.foldLightShade,
      );
    }
  }

  /// With dots they tell the timeframe apart, without them the line does.
  void _line(Canvas canvas, double width) {
    final recent = hasDots(width) ? 0 : data.firstRecent;
    Path path(int from, int to) {
      final path = Path()..moveTo(x(from, width), y(data.values[from]));
      for (var i = from + 1; i <= to; i++) {
        final at = Offset(x(i, width), y(data.values[i]));
        if (data.breaks.any((rest) => rest.after == i - 1)) {
          path.moveTo(at.dx, at.dy);
        } else {
          path.lineTo(at.dx, at.dy);
        }
      }
      return path;
    }

    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeJoin = StrokeJoin.round;
    if (recent > 0) {
      canvas.drawPath(path(0, recent), stroke..color = tones.usual);
    }
    canvas.drawPath(
      path(recent, data.values.length - 1),
      stroke..color = tones.bar,
    );
    if (hasDots(width)) return;
    for (final i in _alone) {
      canvas.drawCircle(
        Offset(x(i, width), y(data.values[i])),
        2.5,
        Paint()..color = i < recent ? tones.usual : tones.bar,
      );
    }
  }

  /// The entries with a break on both sides, which no line reaches.
  Iterable<int> get _alone => [
    for (final rest in data.breaks)
      if (rest.after == 0 ||
          data.breaks.any((other) => other.after == rest.after - 1))
        rest.after,
    if (data.breaks.any((rest) => rest.after == data.values.length - 2))
      data.values.length - 1,
  ];

  void _dot(Canvas canvas, Offset at, Color color) {
    canvas
      ..drawCircle(at, 8, Paint()..color = colors.card)
      ..drawCircle(at, 6, Paint()..color = color);
  }

  TextPainter _text(String text, {bool bold = false}) => TextPainter(
    text: TextSpan(
      text: text,
      style: ZText.tiny.copyWith(
        color: bold ? colors.ink : colors.inkSoft,
        height: 16 / 13,
        fontVariations: bold ? const [FontVariation('wght', 700)] : null,
      ),
    ),
    textDirection: ui.TextDirection.ltr,
    textScaler: scaler,
  )..layout();

  void _grid(Canvas canvas, double width) {
    final line = Paint()..color = colors.line;
    var free = double.negativeInfinity;
    // From the top, so that large labels drop the lower one, not overlap.
    for (final value in gridValues.reversed) {
      final at = y(value.toDouble());
      canvas.drawRect(Rect.fromLTWH(0, at, plotWidth(width), 1), line);
      final label = _text('${numberText(value)} ${data.unit.name}');
      if (at - label.height / 2 >= free) {
        label.paint(canvas, Offset(width - label.width, at - label.height / 2));
        free = at + label.height / 2;
      }
      label.dispose();
    }
  }

  /// How long the breaks were, the longest first, and where that stands.
  List<({String text, double from, double to})> breakLabels(double width) {
    final placed = <({String text, double from, double to})>[];
    final order = [...data.breaks.indexed]
      ..sort((a, b) => b.$2.days - a.$2.days);
    for (final (index, rest) in order) {
      for (final text in [
        if (order.length == 1) '${rest.length} without an entry',
        rest.length,
      ]) {
        final label = _text(text, bold: true);
        final wide = label.width;
        label.dispose();
        if (wide > width * 0.75) continue;
        final from = (folds(width)[index].center.dx - wide / 2).clamp(
          0.0,
          width - wide,
        );
        if (placed.any((p) => from < p.to + 8 && p.from < from + wide + 8)) {
          continue;
        }
        placed.add((text: text, from: from, to: from + wide));
        break;
      }
    }
    return placed;
  }

  void _monthLabels(Canvas canvas, double width) {
    final breaks = breakLabels(width);
    for (final (:text, :from, to: _) in breaks) {
      _text(text, bold: true)
        ..paint(canvas, Offset(from, _months))
        ..dispose();
    }
    var free = 0.0;
    for (final index in monthStarts) {
      final month = data.entries[index].date;
      // The short month, as the wording writes it in a date.
      final label = _text(
        namesYears
            ? '${month.year}'
            : dayText(month, DateTime(month.year, 12, 31)).split(' ').last,
      );
      final double at = (x(index, width) - 10).clamp(
        0.0,
        math.max(0.0, width - label.width),
      );
      if (at >= free &&
          breaks.every((b) => at + label.width + 8 < b.from || at > b.to + 8)) {
        label.paint(canvas, Offset(at, _months));
        free = at + label.width + 8;
      }
      label.dispose();
    }
  }

  @override
  bool shouldRepaint(HistoryPainter old) =>
      data != old.data ||
      _plot != old._plot ||
      selected != old.selected ||
      colors != old.colors ||
      tones != old.tones ||
      scaler != old.scaler;
}
