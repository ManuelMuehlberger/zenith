import 'package:material_ui/material_ui.dart';

import '../../domain/cover_spec.dart';
import '../../domain/history.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/charts.dart';
import '../../ui/day_covers.dart';
import '../../ui/surfaces.dart';
import 'history_data.dart';
import 'month_title.dart';

const _coverSize = 42.0;

/// How much of a cover is left of a workout that is not chosen.
const _dimmed = 0.2;

/// A month with the covers of its workouts on their days.
class CalendarMonthCard extends StatelessWidget {
  const CalendarMonthCard(
    this.month, {
    required this.today,
    required this.onWorkout,
    this.only,
    super.key,
  });

  /// The ids of the workouts that keep their colour, all of them without it.
  final Set<String>? only;
  final HistoryMonth month;
  final DateTime today;
  final ValueChanged<String> onWorkout;

  /// The workouts of each day, the earliest first.
  Map<DateTime, List<PastWorkout>> get _days {
    final days = <DateTime, List<PastWorkout>>{};
    for (final workout in inDayOrder(month.workouts)) {
      days
          .putIfAbsent(DateUtils.dateOnly(workout.startedAt), () => [])
          .add(workout);
    }
    return days;
  }

  /// One workout opens at once, several are offered in a sheet.
  void _open(BuildContext context, List<PastWorkout> workouts) =>
      workouts.length == 1
      ? onWorkout(workouts.single.id)
      : showDaySheet(
          context,
          workouts: workouts,
          today: today,
          onWorkout: onWorkout,
        );

  Widget _covers(BuildContext context, List<PastWorkout> workouts) => DayCovers(
    [for (final workout in workouts) workout.cover],
    size: _coverSize,
    ground: context.z.card,
    edge: context.z.ink.withValues(alpha: 0.06),
  );

  /// The covers of a day. With one workout chosen above, only its own, and a
  /// day without it is dimmed.
  Widget _day(BuildContext context, List<PastWorkout> workouts) {
    final only = this.only;
    if (only == null) return _covers(context, workouts);
    final chosen = workouts.where((w) => only.contains(w.id)).firstOrNull;
    return chosen == null
        ? Opacity(opacity: _dimmed, child: _covers(context, workouts))
        : _covers(context, [chosen]);
  }

  @override
  Widget build(BuildContext context) {
    final days = _days;
    return ZCard(
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: MonthTitle(month, today: today),
          ),
          const SizedBox(height: 9),
          ZCalendar(
            from: month.month,
            to: DateTime(month.month.year, month.month.month + 1, 0),
            today: today,
            days: [
              for (final MapEntry(key: date, value: workouts) in days.entries)
                ZCalendarDay(
                  date: date,
                  cover: _day(context, workouts),
                  label: workouts.length == 1
                      ? '${calendarDayText(date, today)}, '
                            '${workouts.single.name}'
                      : '${longDayText(date, today)}, ${dayNames(workouts)}',
                ),
            ],
            onTap: (date) => _open(context, days[DateUtils.dateOnly(date)]!),
          ),
        ],
      ),
    );
  }
}
