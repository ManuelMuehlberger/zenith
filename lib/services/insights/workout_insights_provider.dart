import '../insights_service.dart';
import 'insights_timeframe_resolver.dart';
import 'workout_filter.dart';

class WorkoutInsightsProvider {
  Future<WorkoutInsights> getData({
    String? timeframe,
    required int monthsBack,
    int? weeksBack,
    InsightsGrouping? grouping,
    Map<String, dynamic> filters = const {},
  }) async {
    final workouts = await InsightsService.instance.getWorkouts();
    final now = DateTime.now();
    final filter = WorkoutFilter(filters);
    final slots = InsightsTimeframeResolver.slots(
      referenceDate: InsightsTimeframeResolver.referenceDate(
        WorkoutFilter.completed(workouts).map((w) => w.startedAt!),
        now,
      ),
      monthsBack: monthsBack,
      weeksBack: weeksBack ?? (timeframe == '1W' ? 1 : null),
      grouping:
          grouping ??
          (timeframe != null
              ? InsightsService.getGroupingForTimeframe(timeframe)
              : InsightsTimeframeResolver.resolveGrouping(
                  monthsBack: monthsBack,
                  weeksBack: weeksBack,
                )),
    );

    final matching = filter.apply(workouts, now);
    final counts = <InsightDataPoint>[];
    final hours = <InsightDataPoint>[];
    final weights = <InsightDataPoint>[];
    for (final slot in slots) {
      final inSlot = matching.where((w) => slot.contains(w.startedAt!));
      final minutes = inSlot.fold(0, (sum, w) => sum + w.durationMinutes);
      final weight = inSlot.fold(0.0, (sum, w) => sum + filter.volumeOf(w));
      final count = inSlot.length.toDouble();
      counts.add(InsightDataPoint(date: slot.start, value: count));
      hours.add(InsightDataPoint(date: slot.start, value: minutes / 60));
      weights.add(InsightDataPoint(date: slot.start, value: weight));
    }

    final totalWorkouts = _total(counts).round();
    final totalHours = _total(hours);
    final totalWeight = _total(weights);
    return WorkoutInsights(
      totalWorkouts: totalWorkouts,
      totalHours: totalHours,
      totalWeight: totalWeight,
      trendWorkouts: counts,
      trendHours: hours,
      trendWeight: weights,
      averageWorkoutDuration: totalWorkouts > 0
          ? totalHours / totalWorkouts
          : 0,
      averageWeightPerWorkout: totalWorkouts > 0
          ? totalWeight / totalWorkouts
          : 0,
      lastUpdated: now,
    );
  }

  double _total(List<InsightDataPoint> points) =>
      points.fold(0, (sum, point) => sum + point.value);
}
