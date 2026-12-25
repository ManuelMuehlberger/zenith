import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../domain/periods.dart';
import '../../domain/wording.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/charts/scrub.dart';
import 'weight_data.dart';

/// All entries, evenly spaced, with those before the timeframe grey and the
/// chosen one orange.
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
      scaler: scaler,
      least: least,
    );
    return ChartScrub(
      count: data.values.length,
      selected: selected,
      onSelected: onSelected,
      indexAt: painter.indexAt,
      describe: (index) =>
          '${data.amount(data.values[index])}, ${data.dayOf(index)}',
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

  double x(int index, double width) =>
      plotWidth(width) / data.values.length * (index + 0.5);

  double y(double value) =>
      _bottom - (value - _low) / (_high - _low) * (_bottom - _top);

  bool hasDots(double width) =>
      plotWidth(width) / data.values.length >= _dotSpacing;

  int indexAt(double dx, double width) =>
      (dx / plotWidth(width) * data.values.length).floor().clamp(
        0,
        data.values.length - 1,
      );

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
          i < data.firstRecent ? ChartPalette.usual : ChartPalette.bar,
        );
      }
    }
    _dot(canvas, chosen, colors.accent);
    _monthLabels(canvas, width);
  }

  /// With dots they tell the timeframe apart, without them the line does.
  void _line(Canvas canvas, double width) {
    final recent = hasDots(width) ? 0 : data.firstRecent;
    Path path(int from, int to) {
      final path = Path()..moveTo(x(from, width), y(data.values[from]));
      for (var i = from + 1; i <= to; i++) {
        path.lineTo(x(i, width), y(data.values[i]));
      }
      return path;
    }

    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeJoin = StrokeJoin.round;
    if (recent > 0) {
      canvas.drawPath(path(0, recent), stroke..color = ChartPalette.usual);
    }
    canvas.drawPath(
      path(recent, data.values.length - 1),
      stroke..color = ChartPalette.bar,
    );
  }

  void _dot(Canvas canvas, Offset at, Color color) {
    canvas
      ..drawCircle(at, 8, Paint()..color = colors.card)
      ..drawCircle(at, 6, Paint()..color = color);
  }

  TextPainter _text(String text) => TextPainter(
    text: TextSpan(
      text: text,
      style: ZText.tiny.copyWith(color: colors.inkSoft, height: 16 / 13),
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

  void _monthLabels(Canvas canvas, double width) {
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
      if (at >= free) {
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
      scaler != old.scaler;
}
