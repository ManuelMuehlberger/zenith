import '../../domain/calendar.dart';
import '../../domain/insights.dart';
import '../../domain/stores.dart';

/// The workout time report and the workouts of each of its weeks, read once for
/// each change.
class WorkoutTimeData {
  WorkoutTimeData._({
    required this.today,
    required this.report,
    required this.mondays,
    required this.workoutsByWeek,
  });

  factory WorkoutTimeData.read(AppStores stores) {
    final report = stores.insights.workoutTime();
    final today = stores.now();
    final weeks = report.minutesByWeek.length;
    final thisWeek = mondayOf(today);
    final counts = List.filled(weeks, 0);
    for (final workout in stores.history.workouts) {
      final ago = daysBetween(mondayOf(workout.startedAt), thisWeek) ~/ 7;
      if (ago >= 0 && ago < weeks) counts[weeks - 1 - ago]++;
    }
    return WorkoutTimeData._(
      today: today,
      report: report,
      mondays: [
        for (var week = 0; week < weeks; week++)
          daysBefore(thisWeek, 7 * (weeks - 1 - week)),
      ],
      workoutsByWeek: counts,
    );
  }

  final DateTime today;
  final WorkoutTimeReport report;

  /// Oldest first, as the minutes of the report.
  final List<DateTime> mondays;
  final List<int> workoutsByWeek;

  /// The average of one week, or without one of all the weeks shown, as the
  /// heading under the dial says.
  int averageMinutes(int? week) {
    final count = week == null ? report.recentWorkouts : workoutsByWeek[week];
    final minutes = week == null
        ? report.recentMinutes
        : report.minutesByWeek[week];
    return count == 0 ? 0 : (minutes / count).round();
  }
}
