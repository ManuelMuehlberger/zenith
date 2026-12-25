import 'package:material_ui/material_ui.dart';

import '../../domain/cover_spec.dart';
import '../../domain/history.dart';
import '../../domain/wording.dart';
import '../../ui/charts.dart';
import '../../ui/cover.dart';
import 'home_data.dart';

/// Covers in the calendar.
const _coverSize = 42.0;

/// Smaller inside its gold frame.
const _framedSize = 38.0;

DateTime _dayOf(DateTime time) => DateTime(time.year, time.month, time.day);

bool _inMonth(PastWorkout workout, DateTime month) =>
    workout.startedAt.year == month.year &&
    workout.startedAt.month == month.month;

int workoutsInMonth(List<PastWorkout> history, DateTime month) =>
    history.where((w) => _inMonth(w, month)).length;

/// One month on a dark card. A day opens its workout, a day with more than one
/// opens the history.
class MonthDays extends StatelessWidget {
  const MonthDays({
    required this.month,
    required this.today,
    required this.history,
    required this.onWorkout,
    required this.onHistory,
    this.compact = false,
    this.goldDay,
    this.onDay,
    super.key,
  });
  final DateTime month;
  final DateTime today;

  /// Newest first.
  final List<PastWorkout> history;
  final ValueChanged<String> onWorkout;
  final VoidCallback onHistory;
  final bool compact;
  final GoldDay? goldDay;

  /// Takes a tap on the gold day instead of opening it, when set.
  final VoidCallback? onDay;

  @override
  Widget build(BuildContext context) {
    final byDay = <DateTime, List<PastWorkout>>{};
    for (final workout in history) {
      if (!_inMonth(workout, month)) continue;
      byDay.putIfAbsent(_dayOf(workout.startedAt), () => []).add(workout);
    }
    return ZCalendar(
      from: DateTime(month.year, month.month),
      to: DateTime(month.year, month.month + 1, 0),
      today: today,
      onDark: true,
      compact: compact,
      days: [
        for (final MapEntry(key: date, value: workouts) in byDay.entries)
          _day(date, workouts),
      ],
      onTap: (date) {
        if (onDay != null && _dayOf(date) == goldDay?.day) return onDay!();
        final workouts = byDay[_dayOf(date)]!;
        workouts.length == 1 ? onWorkout(workouts.single.id) : onHistory();
      },
    );
  }

  ZCalendarDay _day(DateTime date, List<PastWorkout> workouts) {
    final isToday = date == _dayOf(today);
    final names = [for (final w in workouts.reversed) w.name].join(', ');
    final gold = date == goldDay?.day;
    final day = isToday ? 'Today' : longDayText(date, today);
    return ZCalendarDay(
      date: date,
      label: [day, names, if (gold) goldDay!.title].join(', '),
      gold: gold,
      cover: WorkoutCover(
        workouts.first.cover,
        size: gold ? _framedSize : _coverSize,
        ring: true,
      ),
    );
  }
}
