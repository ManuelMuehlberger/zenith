import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/cover.dart';
import '../../domain/history.dart';
import '../../domain/insights.dart';
import '../../domain/profile.dart';
import '../../domain/wording.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/charts/fold.dart';
import '../../ui/charts/scrub.dart';
import '../../ui/cover.dart';
import '../../ui/icons.dart';
import '../../ui/press.dart';
import '../../ui/surfaces.dart';
import 'progress_axis.dart';

const _coverSize = 64.0;
const _barsHeight = 92.0;
const _lowestBar = 3.0;

/// The chosen time in the colour of the cover: what was lifted, when, and one
/// bar for each time.
class ProgressHero extends StatelessWidget {
  const ProgressHero({
    required this.progress,
    required this.axis,
    required this.chosen,
    required this.unit,
    required this.today,
    required this.onChosen,
    required this.onPage,
    this.milestone,
    super.key,
  });
  final WorkoutProgress progress;
  final ProgressAxis axis;
  final int chosen;
  final WeightUnit unit;
  final DateTime today;
  final ValueChanged<int> onChosen;

  /// Moves to the earlier times with -1, to the later ones with 1.
  final ValueChanged<int> onPage;

  /// `50th time`, on gold before the day (CO7).
  final String? milestone;

  /// `3,760 kg`, or `13 sets` where nothing was lifted.
  String _amount(PastWorkout time) => progress.hasWeight && time.totalKg > 0
      ? '${numberText(weightIn(time.totalKg, unit).round())} ${unit.name}'
      : countText(time.setCount, 'set');

  @override
  Widget build(BuildContext context) {
    final color = progress.cover.color;
    final look = context.art.covers.looks[color.index];
    final time = progress.times[chosen];
    final day = dayText(time.startedAt, today);
    final number = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 2,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            _amount(time),
            style: ZText.number.copyWith(
              color: look.ink,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
            textScaler: MediaQuery.textScalerOf(
              context,
            ).clamp(maxScaleFactor: 1.3),
          ),
        ),
        _when(
          context,
          // The number and its unit stay on one line (TY4).
          Text(
            '$day, ${hoursText(time.minutes).replaceAll(' ', '\u00a0')}',
            style: ZText.small.copyWith(color: look.ink),
          ),
        ),
      ],
    );
    return ZCard(
      workout: color,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            spacing: 14,
            children: [
              Expanded(child: number),
              DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: const BorderRadius.all(
                    Radius.circular(_coverSize / 4),
                  ),
                  boxShadow: context.art.shadows.smallCover,
                ),
                child: WorkoutCover(progress.cover, size: _coverSize),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _bars(context, color),
          _dates(context, look),
        ],
      ),
    );
  }

  Widget _when(BuildContext context, Widget day) {
    final milestone = this.milestone;
    if (milestone == null) return day;
    final z = context.z;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Wrap(
        spacing: 10,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Container(
            constraints: const BoxConstraints(minHeight: 28),
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
            decoration: ShapeDecoration(
              gradient: z.goldFrame,
              shape: const StadiumBorder(),
            ),
            child: Text(
              milestone,
              style: ZText.smallStrong.copyWith(
                color: z.onAccent,
                fontVariations: ZText.label.fontVariations,
              ),
            ),
          ),
          day,
        ],
      ),
    );
  }

  Widget _bars(BuildContext context, CoverColor color) {
    final z = context.z;
    final chart = context.art.chart;
    // The chosen bar is white on orange and night, else orange (GR1).
    final (bar, lit) = switch (color) {
      CoverColor.orange => (chart.barOnOrange, z.paper),
      CoverColor.night => (z.dashed, z.paper),
      CoverColor.peach => (chart.barOnPeach, z.accent),
      _ => (chart.bar, z.accent),
    };
    final values = progress.bars;
    return ChartScrub(
      count: values.length,
      selected: chosen,
      onSelected: (index) {
        if (index != null) onChosen(index);
      },
      describe: (index) {
        final time = progress.times[index];
        return '${dayText(time.startedAt, today)}, ${_amount(time)}';
      },
      label: 'Every time',
      focusColor: context.art.covers.looks[color.index].ink,
      indexAt: axis.indexAt,
      child: RepaintBoundary(
        child: CustomPaint(
          size: const Size(double.infinity, _barsHeight),
          painter: ProgressBarsPainter(
            values: values,
            axis: axis,
            chosen: chosen,
            color: bar,
            chosenColor: lit,
          ),
        ),
      ),
    );
  }

  /// The first and last shown day. With more times than fit, buttons beside
  /// them move through all of them.
  Widget _dates(BuildContext context, CoverLook look) {
    final style = ZText.tiny.copyWith(color: look.ink);
    final from = dateText(progress.times[axis.first].startedAt, today);
    final to = dateText(progress.times[axis.end - 1].startedAt, today);
    final dates = Expanded(
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 8,
        children: [
          Text(from, style: style),
          Text(to, style: style),
        ],
      ),
    );
    if (!axis.isPaged) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(children: [dates]),
      );
    }
    final dark = progress.cover.color == CoverColor.night;
    return Row(
      spacing: 4,
      children: [
        _PageButton(
          ZIcon.back,
          label: 'Earlier times',
          ink: look.ink,
          onDark: dark,
          onPressed: axis.first == 0 ? null : () => onPage(-1),
        ),
        dates,
        _PageButton(
          ZIcon.next,
          label: 'Later times',
          ink: look.ink,
          onDark: dark,
          onPressed: axis.end == axis.total ? null : () => onPage(1),
        ),
      ],
    );
  }
}

/// An icon button in the text colour of the card, which is not the one of the
/// appearance on orange.
class _PageButton extends StatelessWidget {
  const _PageButton(
    this.icon, {
    required this.label,
    required this.ink,
    required this.onDark,
    required this.onPressed,
  });
  final ZIcon icon;
  final String label;
  final Color ink;
  final bool onDark;

  /// Null at the end of the times.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => ZTap(
    label: label,
    onTap: onPressed,
    corner: ZSize.headerButton / 2,
    onDark: onDark,
    ring: onDark ? null : ink,
    child: SizedBox.square(
      dimension: ZSize.headerButton,
      child: Center(
        child: ZGlyph(icon, color: onPressed == null ? context.z.dashed : ink),
      ),
    ),
  );
}

class ProgressBarsPainter extends CustomPainter {
  const ProgressBarsPainter({
    required this.values,
    required this.axis,
    required this.chosen,
    required this.color,
    required this.chosenColor,
  });
  final List<double> values;
  final ProgressAxis axis;
  final int chosen;
  final Color color;
  final Color chosenColor;

  @override
  void paint(Canvas canvas, Size size) {
    // Of all times, so that paging keeps the scale.
    final top = values.fold<double>(0, math.max);
    final width = axis.barWidth(size.width);
    double heightOf(int index) => top <= 0
        ? _lowestBar
        : math.max(_lowestBar, values[index] / top * size.height);
    // As high as the bars beside it.
    double edge(int index) =>
        size.height - math.max(foldLeast, heightOf(index));
    for (final after in axis.folds) {
      paintFold(
        canvas,
        Rect.fromCenter(
          center: Offset(axis.foldCenter(after, size.width), size.height / 2),
          width: axis.pleat(size.width),
          height: size.height,
        ),
        stripe: color,
        shade: color.withValues(alpha: .25),
        from: edge(after),
        to: edge(math.min(after + 1, values.length - 1)),
      );
    }
    for (var index = axis.first; index < axis.end; index++) {
      final height = heightOf(index);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            axis.xOf(index, size.width) - width / 2,
            size.height - height,
            width,
            height,
          ),
          Radius.circular(math.min(5, width / 3)),
        ),
        Paint()..color = index == chosen ? chosenColor : color,
      );
    }
  }

  @override
  bool shouldRepaint(ProgressBarsPainter old) =>
      chosen != old.chosen ||
      axis.first != old.axis.first ||
      axis.count != old.axis.count ||
      !setEquals(axis.folds, old.axis.folds) ||
      color != old.color ||
      chosenColor != old.chosenColor ||
      !listEquals(values, old.values);
}
