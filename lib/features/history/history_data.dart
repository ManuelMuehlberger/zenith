import '../../domain/history.dart';
import '../../domain/insights.dart';
import '../../domain/stores.dart';

/// One month and its workouts, newest first.
class HistoryMonth {
  const HistoryMonth(this.month, this.workouts);

  /// The first day of the month.
  final DateTime month;
  final List<PastWorkout> workouts;
}

/// What the history page shows, read once for each change.
class HistoryData {
  HistoryData._({required this.today, required this.months, this.report});

  factory HistoryData.read(AppStores stores) {
    final workouts = stores.history.workouts;
    final today = stores.now();
    return HistoryData._(
      today: today,
      months: _monthsOf(workouts, today),
      report: workouts.isEmpty ? null : stores.insights.workoutTime(),
    );
  }

  final DateTime today;

  /// Every month from the newest to the one of the first workout, also those
  /// without one, because the calendar has no holes.
  final List<HistoryMonth> months;

  /// Null without any workout.
  final WorkoutTimeReport? report;

  static List<HistoryMonth> _monthsOf(
    List<PastWorkout> workouts,
    DateTime today,
  ) {
    final byMonth = <DateTime, List<PastWorkout>>{};
    for (final workout in workouts) {
      final start = workout.startedAt;
      byMonth
          .putIfAbsent(DateTime(start.year, start.month), () => [])
          .add(workout);
    }
    var newest = DateTime(today.year, today.month);
    var oldest = newest;
    for (final month in byMonth.keys) {
      if (month.isAfter(newest)) newest = month;
      if (month.isBefore(oldest)) oldest = month;
    }
    return [
      for (
        var month = newest;
        !month.isBefore(oldest);
        month = DateTime(month.year, month.month - 1)
      )
        HistoryMonth(month, byMonth[month] ?? const []),
    ];
  }
}
