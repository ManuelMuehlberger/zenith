import 'package:material_ui/material_ui.dart';

import '../../domain/cover_spec.dart';
import '../../domain/history.dart';
import '../../theme/zenith_tokens.dart';
import '../../ui/charts.dart';
import '../../ui/cover.dart';
import 'home_words.dart';

/// Covers in the calendar.
const _coverSize = 42.0;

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
    super.key,
  });
  final DateTime month;
  final DateTime today;

  /// Newest first.
  final List<PastWorkout> history;
  final ValueChanged<String> onWorkout;
  final VoidCallback onHistory;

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
      days: [
        for (final MapEntry(key: date, value: workouts) in byDay.entries)
          _day(context, date, workouts),
      ],
      onTap: (date) {
        final workouts = byDay[_dayOf(date)]!;
        workouts.length == 1 ? onWorkout(workouts.single.id) : onHistory();
      },
    );
  }

  ZCalendarDay _day(
    BuildContext context,
    DateTime date,
    List<PastWorkout> workouts,
  ) {
    final isToday = date == _dayOf(today);
    final names = [for (final w in workouts.reversed) w.name].join(', ');
    final cover = WorkoutCover(
      workouts.first.cover,
      size: _coverSize,
      ring: true,
    );
    return ZCalendarDay(
      date: date,
      label: '${isToday ? 'Today' : longDayText(date)}, $names',
      cover: isToday
          ? CustomPaint(
              foregroundPainter: _TodayRing(
                context.z.training,
                context.z.accent,
              ),
              child: cover,
            )
          : cover,
    );
  }
}

/// Marks today's cover: a dark gap, then the accent. Drawn around the cover, so
/// that it takes no room.
class _TodayRing extends CustomPainter {
  const _TodayRing(this.gap, this.accent);
  final Color gap;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final cover = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(size.width / 4),
    );
    Paint stroke(Color color) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = color;
    canvas
      ..drawRRect(cover.inflate(1), stroke(gap))
      ..drawRRect(cover.inflate(3), stroke(accent));
  }

  @override
  bool shouldRepaint(_TodayRing old) => gap != old.gap || accent != old.accent;
}
