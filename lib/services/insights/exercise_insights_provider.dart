import 'dart:math';

import '../insights_service.dart';
import 'exercise_trend_provider.dart';
import 'insights_timeframe_resolver.dart';

class ExerciseInsightsProvider {
  Future<ExerciseInsights> getData({
    required String exerciseName,
    required int monthsBack,
    int? weeksBack,
    InsightsGrouping? grouping,
  }) async {
    final instances = await ExerciseTrendProvider.instancesOf(exerciseName);
    if (instances.isEmpty) {
      return ExerciseInsights.empty(exerciseName);
    }

    final now = DateTime.now();
    final slots = InsightsTimeframeResolver.slots(
      referenceDate: InsightsTimeframeResolver.referenceDate(
        instances.map((instance) => instance.date),
        now,
      ),
      monthsBack: monthsBack,
      weeksBack: weeksBack,
      grouping: InsightsTimeframeResolver.resolveGrouping(
        monthsBack: monthsBack,
        weeksBack: weeksBack,
        grouping: grouping,
      ),
    );

    // The totals cover the same period as the charts next to them.
    final recent = instances.where(
      (i) => !i.date.isBefore(slots.first.start) && !i.date.isAfter(now),
    );
    final sessions = recent.length;
    final sets = recent.fold(0, (sum, i) => sum + i.totalSets);
    final reps = recent.fold(0, (sum, i) => sum + i.totalReps);
    final weight = recent.fold(0.0, (sum, i) => sum + i.totalWeight);

    return ExerciseInsights(
      exerciseName: exerciseName,
      totalSessions: sessions,
      totalSets: sets,
      totalReps: reps,
      totalWeight: weight,
      maxWeight: recent.fold(0, (best, i) => max(best, i.maxWeight)),
      averageWeight: sets > 0 ? weight / sets : 0,
      averageReps: sets > 0 ? reps / sets : 0,
      averageSets: sessions > 0 ? sets / sessions : 0,
      monthlyVolume: ExerciseTrendProvider.trendOf(
        ExerciseTrendType.volume,
        instances,
        slots,
      ),
      monthlyMaxWeight: ExerciseTrendProvider.trendOf(
        ExerciseTrendType.maxWeight,
        instances,
        slots,
      ),
      monthlyFrequency: ExerciseTrendProvider.trendOf(
        ExerciseTrendType.frequency,
        instances,
        slots,
      ),
      lastUpdated: now,
    );
  }
}
