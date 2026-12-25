import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../domain/cover_spec.dart';
import '../../domain/history.dart';
import '../../domain/wording.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/charts.dart';
import '../../ui/cover.dart';
import '../../ui/surfaces.dart';
import 'history_data.dart';
import 'month_title.dart';
import 'workout_row.dart';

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

  /// The workouts of each day, newest first.
  Map<DateTime, List<PastWorkout>> get _days {
    final days = <DateTime, List<PastWorkout>>{};
    for (final workout in month.workouts) {
      days
          .putIfAbsent(DateUtils.dateOnly(workout.startedAt), () => [])
          .add(workout);
    }
    return days;
  }

  /// One workout opens at once, several are offered in a sheet.
  void _open(BuildContext context, List<PastWorkout> workouts) {
    if (workouts.length == 1) return onWorkout(workouts.single.id);
    unawaited(
      showZSheet<void>(
        context,
        title: dayText(workouts.first.startedAt, today),
        builder: (sheet) => Column(
          children: [
            for (final workout in workouts)
              WorkoutRow(
                workout,
                subtitle: timeOfDayText(workout.startedAt),
                onTap: () {
                  Navigator.of(sheet).pop();
                  onWorkout(workout.id);
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _cover(BuildContext context, PastWorkout workout) => DecoratedBox(
    // The thin edge that sets a white cover off from the card.
    decoration: ShapeDecoration(
      shape: RoundedRectangleBorder(
        side: BorderSide(
          color: context.z.ink.withValues(alpha: 0.06),
          strokeAlign: BorderSide.strokeAlignOutside,
        ),
        borderRadius: const BorderRadius.all(Radius.circular(_coverSize / 4)),
      ),
    ),
    child: WorkoutCover(workout.cover, size: _coverSize),
  );

  /// The first workout of a day, or the first one that is chosen. A day
  /// without one is dimmed.
  Widget _day(BuildContext context, List<PastWorkout> workouts) {
    final only = this.only;
    if (only == null) return _cover(context, workouts.first);
    final chosen = workouts.where((w) => only.contains(w.id)).firstOrNull;
    return chosen == null
        ? Opacity(opacity: _dimmed, child: _cover(context, workouts.first))
        : _cover(context, chosen);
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
                  label: [
                    calendarDayText(date, today),
                    for (final workout in workouts) workout.name,
                  ].join(', '),
                ),
            ],
            onTap: (date) => _open(context, days[DateUtils.dateOnly(date)]!),
          ),
        ],
      ),
    );
  }
}
