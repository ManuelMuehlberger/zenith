import '../../domain/history.dart';
import '../../domain/insights.dart';
import '../../domain/stores.dart';
import '../../domain/workout_groups.dart';

/// One month and its workouts, newest first.
class HistoryMonth {
  const HistoryMonth(this.month, this.workouts);

  /// The first day of the month.
  final DateTime month;
  final List<PastWorkout> workouts;
}

/// What the history page shows, read once for each change.
class HistoryData {
  HistoryData._({
    required this.today,
    required this.months,
    required this.groups,
    this.report,
  });

  factory HistoryData.read(AppStores stores) {
    final workouts = stores.history.workouts;
    final today = stores.now();
    return HistoryData._(
      today: today,
      months: _monthsOf(workouts, today),
      groups: workoutGroups(workouts),
      report: workouts.isEmpty ? null : stores.insights.workoutTime(),
    );
  }

  final DateTime today;

  /// Every month from the newest to the one of the first workout, also those
  /// without one, because the calendar has no holes.
  final List<HistoryMonth> months;

  /// The workouts to choose one of, the most done first.
  final List<WorkoutGroup> groups;

  /// Null without any workout.
  final WorkoutTimeReport? report;

  /// The group with the workout [id], null when there is none.
  WorkoutGroup? groupOf(String? id) =>
      groups.where((group) => group.ids.contains(id)).firstOrNull;

  /// The months with only the workouts of [group], without the empty ones.
  List<HistoryMonth> monthsOf(WorkoutGroup group) => [
    for (final month in months)
      if (month.workouts.where((w) => group.ids.contains(w.id)).toList()
          case final list when list.isNotEmpty)
        HistoryMonth(month.month, list),
  ];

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
