import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../domain/calendar.dart';
import '../../domain/cover_spec.dart';
import '../../domain/history.dart';
import '../../domain/wording.dart';
import '../../theme/palettes.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/charts.dart';
import '../../ui/cover.dart';
import '../../ui/day_covers.dart';
import '../../ui/press.dart';
import '../../ui/surfaces.dart';
import '../../ui/text_scale.dart';
import 'insight_card.dart';
import 'insights_data.dart';
import 'insights_texts.dart';

/// Count and time, which open the history.
class _Header extends StatelessWidget {
  const _Header({required this.count, this.note, required this.onTap});
  final int count;
  final String? note;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final title = countText(count, 'workout');
    return ZTap(
      label: [title, ?note].join(', '),
      onTap: onTap,
      corner: ZSize.iconCorner,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          spacing: 8,
          children: [
            // The note goes below the count where both do not fit.
            Expanded(
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                children: [
                  Text(title, style: ZText.label),
                  if (note case final note?)
                    Text(
                      note,
                      style: ZText.small.copyWith(color: context.z.inkSoft),
                    ),
                ],
              ),
            ),
            // The drawing has room on its right, which sticks out.
            SizedBox(
              width: 14,
              height: 18,
              child: OverflowBox(
                maxWidth: 18,
                alignment: Alignment.centerLeft,
                child: CardArrow(context.z.ink),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 7 days: the cover of each workout, four to a row.
class WeekWorkoutsCard extends StatelessWidget {
  const WeekWorkoutsCard({
    required this.data,
    required this.onHistory,
    required this.onWorkout,
    super.key,
  });
  final InsightsData data;
  final VoidCallback onHistory;
  final ValueChanged<String> onWorkout;

  @override
  Widget build(BuildContext context) => ZCard(
    padding: const EdgeInsets.fromLTRB(18, 2, 18, 16),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Header(
          count: data.workouts.length,
          note: data.workouts.isEmpty ? null : hoursText(data.minutes),
          onTap: onHistory,
        ),
        if (data.workouts.isEmpty)
          Text(
            noRecentWorkoutsText,
            style: ZText.body.copyWith(color: context.z.inkSoft),
          )
        else ...[
          const SizedBox(height: 4),
          LayoutBuilder(builder: _covers),
        ],
      ],
    ),
  );

  Widget _covers(BuildContext context, BoxConstraints box) {
    // Names need more room with large text (TY7).
    final large = hasLargeText(context);
    final columns = large ? 2 : 4;
    final width =
        (box.maxWidth - ZSize.gap * (columns - 1)) / columns.toDouble();
    return Wrap(
      spacing: ZSize.gap,
      runSpacing: ZSize.gap,
      children: [
        for (final workout in data.workouts)
          SizedBox(width: width, child: _cover(context, workout, width)),
      ],
    );
  }

  Widget _cover(BuildContext context, PastWorkout workout, double width) =>
      ZTap(
        label: '${workout.name}, ${dayText(workout.startedAt, data.today)}',
        onTap: () => onWorkout(workout.id),
        corner: ZSize.fieldCorner,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            WorkoutCover(workout.cover, size: width),
            const SizedBox(height: 8),
            Text(
              workout.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: ZText.smallStrong,
            ),
            Text(
              coverDayText(workout.startedAt, data.today),
              style: ZText.tiny.copyWith(color: context.z.inkSoft),
            ),
          ],
        ),
      );
}

/// 4 weeks: the covers in a calendar.
class CalendarCard extends StatelessWidget {
  const CalendarCard({
    required this.data,
    required this.onHistory,
    required this.onWorkout,
    super.key,
  });
  final InsightsData data;
  final VoidCallback onHistory;
  final ValueChanged<String> onWorkout;

  static const _coverSize = 42.0;

  @override
  Widget build(BuildContext context) => ZCard(
    // The days reach a little further out than the title.
    padding: const EdgeInsets.fromLTRB(14, 2, 14, 14),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: _Header(
            count: data.workouts.length,
            note: data.workouts.isEmpty
                ? null
                : '${hoursText(data.averageMinutes)} average',
            onTap: onHistory,
          ),
        ),
        ZCalendar(
          from: daysBefore(data.today, daysBack(data.frame) - 1),
          to: data.today,
          today: data.today,
          days: [for (final workouts in _days.values) _day(context, workouts)],
          onTap: (date) => _open(context, date),
        ),
      ],
    ),
  );

  /// The workouts of each day, the earliest first.
  Map<DateTime, List<PastWorkout>> get _days {
    final days = <DateTime, List<PastWorkout>>{};
    for (final workout in inDayOrder(data.workouts)) {
      days
          .putIfAbsent(DateUtils.dateOnly(workout.startedAt), () => [])
          .add(workout);
    }
    return days;
  }

  /// One workout opens at once, several are offered in a sheet.
  void _open(BuildContext context, DateTime date) {
    final there = _days[DateUtils.dateOnly(date)]!;
    there.length == 1
        ? onWorkout(there.single.id)
        : showDaySheet(
            context,
            workouts: there,
            today: data.today,
            onWorkout: onWorkout,
          );
  }

  ZCalendarDay _day(BuildContext context, List<PastWorkout> workouts) {
    final date = workouts.first.startedAt;
    return ZCalendarDay(
      date: date,
      label: workouts.length == 1
          ? '${workouts.single.name}, ${calendarDayText(date, data.today)}'
          : '${longDayText(date, data.today)}, ${dayNames(workouts)}',
      cover: DayCovers(
        [for (final workout in workouts) workout.cover],
        size: _coverSize,
        ground: context.z.card,
        edge: context.z.ink.withValues(alpha: 0.06),
      ),
    );
  }
}

/// 6 months: a dot for every workout, one column for each week.
class WorkoutsTile extends StatelessWidget {
  const WorkoutsTile({required this.data, required this.onTap, super.key});
  final InsightsData data;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InsightTile(
    title: 'Workouts',
    surface: ZSurface.white,
    onTap: onTap,
    graph: Padding(
      padding: const EdgeInsets.symmetric(horizontal: ZSize.tilePadding),
      child: _WeekDots(data.dots.weeks),
    ),
    value: numberText(data.dots.workouts),
    note: '${numberText(data.dots.perWeek)} a week',
  );
}

class _WeekDots extends StatelessWidget {
  const _WeekDots(this.weeks);
  final List<int> weeks;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: const Size(double.infinity, 62),
      painter: _DotsPainter(weeks, context.art.chart.bar, context.z.accent),
    ),
  );
}

class _DotsPainter extends CustomPainter {
  _DotsPainter(this.weeks, this.color, this.now);
  final List<int> weeks;
  final Color color;
  final Color now;

  static const _dot = 6.0;
  static const _step = 13.0;
  static const _foot = 60.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (weeks.isEmpty) return;
    final between = weeks.length == 1
        ? 0.0
        : (size.width - _dot) / (weeks.length - 1);
    final radius = weeks.length == 1
        ? _dot / 2
        : min(_dot, max(2.0, between - 1)) / 2;
    final most = weeks.reduce(max);
    // Very busy weeks move their dots closer.
    final rise = most > 1 ? min(_step, (_foot - _dot) / (most - 1)) : _step;
    for (final (week, count) in weeks.indexed) {
      final x = weeks.length == 1 ? _dot / 2 : _dot / 2 + week * between;
      final paint = Paint()..color = week == weeks.length - 1 ? now : color;
      for (var i = 0; i < count; i++) {
        canvas.drawCircle(
          Offset(x, _foot - _dot / 2 - i * rise),
          radius,
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_DotsPainter old) =>
      weeks != old.weeks || color != old.color || now != old.now;
}
