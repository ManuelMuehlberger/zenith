import 'dart:math';

import '../insights_service.dart';
import '../user_service.dart';
import 'insight_data_provider.dart';
import 'insights_timeframe_resolver.dart';
import 'workout_filter.dart';

enum WorkoutTrendType { count, duration, volume, sets }

class WorkoutTrendProvider implements InsightDataProvider {
  final WorkoutTrendType type;

  WorkoutTrendProvider(this.type);

  @override
  Future<List<InsightDataPoint>> getData({
    required String timeframe,
    required int monthsBack,
    Map<String, dynamic> filters = const {},
  }) async {
    final workouts = await InsightsService.instance.getWorkouts();
    final completed = WorkoutFilter.completed(workouts);
    if (completed.isEmpty) {
      return [];
    }

    final now = DateTime.now();
    final slots = InsightsTimeframeResolver.slots(
      referenceDate: InsightsTimeframeResolver.referenceDate(
        completed.map((w) => w.startedAt!),
        now,
      ),
      monthsBack: monthsBack,
      weeksBack: InsightsTimeframeResolver.weeksBackFor(
        timeframe: timeframe,
        monthsBack: monthsBack,
      ),
      grouping: InsightsService.getGroupingForTimeframe(timeframe),
    );

    final filter = WorkoutFilter(filters);
    final matching = filter.apply(workouts, now);
    return [
      for (final slot in slots)
        _point(slot.start, [
          for (final workout in matching)
            if (slot.contains(workout.startedAt!))
              switch (type) {
                WorkoutTrendType.count => 1,
                WorkoutTrendType.duration => workout.durationMinutes.toDouble(),
                WorkoutTrendType.volume => UserService.instance.displayWeight(
                  filter.volumeOf(workout),
                ),
                WorkoutTrendType.sets => filter.setCountOf(workout).toDouble(),
              },
        ]),
    ];
  }

  /// The value is the total of the slot, and the range is per workout. A
  /// duration has its total in hours and its range in minutes.
  InsightDataPoint _point(DateTime date, List<double> perWorkout) {
    final total = perWorkout.fold(0.0, (sum, value) => sum + value);
    final isCount = type == WorkoutTrendType.count;
    return InsightDataPoint(
      date: date,
      value: type == WorkoutTrendType.duration ? total / 60 : total,
      minValue: isCount || perWorkout.isEmpty ? 0 : perWorkout.reduce(min),
      maxValue: isCount
          ? total
          : perWorkout.isEmpty
          ? 0
          : perWorkout.reduce(max),
      count: perWorkout.length,
    );
  }
}
