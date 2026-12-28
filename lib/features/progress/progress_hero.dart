import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/breaks.dart';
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

/// The room under a fold for the dots of the times without weight.
const _dotRoom = 11.0;
const _dot = 2.6;
const _litDot = 5.0;

/// The breaks in lifting while the workout went on without any weight: the
/// times before and after. The second one is the number of times where nothing
/// was lifted since. A break of the whole workout alone is not one of them.
List<(int, int)> _pauses(List<PastWorkout> times, DateTime today) {
  final lifted = [
    for (final (i, time) in times.indexed)
      if (time.totalKg > 0) i,
  ];
  return [
    for (final gap in breaksIn([
      for (final i in lifted) times[i].startedAt,
    ], today))
      (
        lifted[gap.after],
        gap.after + 1 < lifted.length ? lifted[gap.after + 1] : times.length,
      ),
  ].where((pause) => pause.$2 - pause.$1 > 1).toList();
}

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
    final pauses = _pauses(progress.times, today);
    final paused = _isPaused(pauses, chosen);
    final number = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 2,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            paused ? hoursText(time.minutes) : _amount(time),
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
            paused
                ? '$day, without weights'
                : '$day, ${hoursText(time.minutes).replaceAll(' ', '\u00a0')}',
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
          _bars(context, color, pauses),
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

  static bool _isPaused(List<(int, int)> pauses, int index) =>
      pauses.any((pause) => index > pause.$1 && index < pause.$2);

  Widget _bars(
    BuildContext context,
    CoverColor color,
    List<(int, int)> pauses,
  ) {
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
        final what = _isPaused(pauses, index)
            ? '${hoursText(time.minutes)}, without weights'
            : _amount(time);
        return '${dayText(time.startedAt, today)}, $what';
      },
      label: 'Every time',
      focusColor: context.art.covers.looks[color.index].ink,
      indexAt: axis.indexAt,
      child: RepaintBoundary(
        child: CustomPaint(
          size: const Size(double.infinity, _barsHeight),
          painter: ProgressBarsPainter(
            values: values,
            pauses: pauses,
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
    this.pauses = const [],
    required this.axis,
    required this.chosen,
    required this.color,
    required this.chosenColor,
  });
  final List<double> values;

  /// The breaks in lifting, folded over their whole gap with a dot under the
  /// fold for each of their times.
  final List<(int, int)> pauses;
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
    void fold(Rect rect, double from, double to) => paintFold(
      canvas,
      rect,
      stripe: color.withValues(alpha: .5),
      shade: color.withValues(alpha: .12),
      from: from,
      to: to,
    );
    for (final after in axis.folds) {
      // The fold of a pause covers it, but not the one after the last time.
      if (pauses.any(
        (p) => p.$1 <= after && after < math.min(p.$2, values.length - 1),
      )) {
        continue;
      }
      fold(
        Rect.fromCenter(
          center: Offset(axis.foldCenter(after, size.width), size.height / 2),
          width: axis.pleat(size.width),
          height: size.height,
        ),
        edge(after),
        edge(math.min(after + 1, values.length - 1)),
      );
    }
    final bottom = size.height - _dotRoom;
    double over(int index) => math.min(edge(index), bottom - foldLeast);
    final paused = <int>{};
    for (final (left, right) in pauses) {
      if (right <= axis.first || left >= axis.end - 1) continue;
      for (var i = left + 1; i < right; i++) {
        paused.add(i);
      }
      final from = axis.shows(left)
          ? axis.xOf(left, size.width) + width / 2 + 2
          : 0.0;
      final next = right < values.length;
      final to = next && axis.shows(right)
          ? axis.xOf(right, size.width) - width / 2 - 2
          : size.width -
                (!next && axis.folds.contains(right - 1)
                    ? axis.pleat(size.width)
                    : 0);
      if (to <= from) continue;
      fold(
        Rect.fromLTRB(from, 0, to, bottom),
        over(left),
        over(next ? right : left),
      );
    }
    for (var index = axis.first; index < axis.end; index++) {
      final paint = Paint()..color = index == chosen ? chosenColor : color;
      if (paused.contains(index)) {
        canvas.drawCircle(
          Offset(axis.xOf(index, size.width), size.height - _litDot),
          index == chosen ? _litDot : _dot,
          paint,
        );
        continue;
      }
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
        paint,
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
      !listEquals(values, old.values) ||
      !listEquals(pauses, old.pauses);
}
