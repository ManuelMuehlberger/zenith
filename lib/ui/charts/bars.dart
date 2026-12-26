import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/insights.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../surfaces.dart';
import 'scrub.dart';

/// Bars with an optional usual band. Dragging selects a bar.
///
/// [highlighted] is the chosen time span. A [selected] bar takes its place.
/// The colours follow from the card around it, [onOrange] is for orange that is
/// not a [ZCard].
class ZBars extends StatelessWidget {
  const ZBars({
    required this.values,
    this.selected,
    this.highlighted = const {},
    this.usual,
    this.height = 130,
    this.onSelected,
    required this.describe,
    this.onOrange = false,
    this.inside,
    this.below,
    this.bleed = 0,
    super.key,
  });
  final List<double> values;
  final int? selected;
  final Set<int> highlighted;
  final UsualRange? usual;
  final double height;
  final ValueChanged<int?>? onSelected;
  final String Function(int) describe;
  final bool onOrange;

  /// A short text at the top of each bar. It makes the bars wide columns.
  final List<String>? inside;

  /// A short text under each bar.
  final List<String>? below;

  /// How far the usual band reaches past both sides, to the edges of a card.
  final double bleed;

  /// The other bars and their numbers, a chosen bar, and the text beside them.
  _BarColours _colours(BuildContext context) {
    final z = context.z;
    final chart = context.art.chart;
    return switch (onOrange ? ZSurface.orange : surfaceAround(context)) {
      ZSurface.orange => (
        bar: chart.barOnOrange,
        onBar: chart.onBarOnOrange,
        lit: z.paper,
        ink: z.onAccent,
      ),
      ZSurface.peach => (
        bar: chart.barOnPeach,
        onBar: chart.onBar,
        lit: z.accent,
        ink: z.onPeach,
      ),
      _ => (bar: chart.bar, onBar: chart.onBar, lit: z.accent, ink: z.ink),
    };
  }

  @override
  Widget build(BuildContext context) {
    if (values.isEmpty) return SizedBox(height: height);
    final colours = _colours(context);
    final wide = inside != null;
    final painter = _BarsPainter(
      values: values,
      lit: selected == null ? highlighted : {selected!},
      usual: usual,
      colours: colours,
      band: context.art.chart.band,
      onLit: context.art.chart.onChosenBar,
      inside: inside,
      scaler: MediaQuery.textScalerOf(context),
      bleed: bleed,
    );
    final chart = ChartScrub(
      count: values.length,
      selected: selected,
      onSelected: onSelected,
      describe: describe,
      focusColor: colours.ink,
      indexAt: (dx, width) =>
          (dx / width * values.length).floor().clamp(0, values.length - 1),
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size(double.infinity, height),
          painter: painter,
          child: SizedBox(height: height, width: double.infinity),
        ),
      ),
    );
    final captions = below;
    if (captions == null) return chart;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        chart,
        ExcludeSemantics(child: _captions(captions, wide, colours.ink)),
      ],
    );
  }

  Widget _captions(List<String> captions, bool wide, Color ink) => Row(
    // Without columns the bars sit in the middle of equal slots.
    spacing: wide ? _BarsPainter.wideGap : 0,
    children: [
      for (final caption in captions)
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(caption, style: ZText.tiny.copyWith(color: ink)),
          ),
        ),
    ],
  );
}

typedef _BarColours = ({Color bar, Color onBar, Color lit, Color ink});

class _BarsPainter extends CustomPainter {
  _BarsPainter({
    required this.values,
    required this.lit,
    required this.usual,
    required this.colours,
    required this.band,
    required this.onLit,
    required this.inside,
    required this.scaler,
    required this.bleed,
  });
  final List<double> values;
  final Set<int> lit;
  final UsualRange? usual;
  final _BarColours colours;
  final Color band;
  final Color onLit;
  final List<String>? inside;
  final TextScaler scaler;
  final double bleed;

  static const gap = 6.0;

  /// The most of its slot that a gap takes, where there are many bars.
  static const _gapShare = 0.35;
  static const wideGap = 12.0;
  static const _maxWidth = 44.0;
  static const _minHeight = 3.0;

  double get _top => values.fold(usual?.high ?? 0, math.max);

  double _heightOf(double value, double full) {
    final top = _top;
    if (top <= 0 || value <= 0) return _minHeight;
    return math.max(_minHeight, (full * value / top).roundToDouble());
  }

  Rect _bar(int index, Size size) {
    final height = _heightOf(values[index], size.height);
    final double left;
    final double width;
    if (inside != null) {
      width = (size.width - wideGap * (values.length - 1)) / values.length;
      left = index * (width + wideGap);
    } else {
      final slot = size.width / values.length;
      width = math.min(
        _maxWidth,
        math.max(1, slot - math.min(gap, slot * _gapShare)),
      );
      left = index * slot + (slot - width) / 2;
    }
    return Rect.fromLTWH(left, size.height - height, width, height);
  }

  void _band(Canvas canvas, Size size) {
    final range = usual;
    if (range == null || range.high <= 0 || _top <= 0) return;
    final low = size.height * range.low / _top;
    final high = math.max(4, size.height * (range.high - range.low) / _top);
    canvas.drawRect(
      Rect.fromLTWH(
        -bleed,
        size.height - low - high,
        size.width + 2 * bleed,
        high.toDouble(),
      ),
      Paint()..color = band,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    _band(canvas, size);
    for (var index = 0; index < values.length; index++) {
      final bar = _bar(index, size);
      final isLit = lit.contains(index);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          bar,
          Radius.circular(math.min(bar.width / 3, 12)),
        ),
        Paint()..color = isLit ? colours.lit : colours.bar,
      );
      if (inside case final texts?) _label(canvas, texts[index], bar, isLit);
    }
  }

  void _label(Canvas canvas, String text, Rect bar, bool isLit) {
    final style = ZText.smallStrong.copyWith(
      fontVariations: const [FontVariation('wght', 750)],
      height: 1.2,
      color: isLit ? onLit : colours.onBar,
    );
    final label = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    // A bar that is too short carries its number above itself.
    final fits = bar.height >= label.height + 10;
    if (!fits) {
      label
        ..text = TextSpan(
          text: text,
          style: style.copyWith(color: colours.ink),
        )
        ..layout();
    }
    final scale = math.min(1.0, (bar.width - 4) / label.width);
    canvas
      ..save()
      ..translate(
        bar.center.dx,
        fits ? bar.top + 8 : bar.top - label.height * scale - 2,
      )
      ..scale(scale);
    label.paint(canvas, Offset(-label.width / 2, 0));
    canvas.restore();
    label.dispose();
  }

  @override
  bool shouldRepaint(_BarsPainter old) =>
      !listEquals(values, old.values) ||
      !setEquals(lit, old.lit) ||
      !listEquals(inside, old.inside) ||
      usual?.low != old.usual?.low ||
      usual?.high != old.usual?.high ||
      colours != old.colours ||
      band != old.band ||
      onLit != old.onLit ||
      scaler != old.scaler ||
      bleed != old.bleed;
}
