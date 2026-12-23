import 'dart:math';

import '../insights_service.dart';
import '../user_service.dart';
import 'insight_data_provider.dart';
import 'insights_timeframe_resolver.dart';
import 'workout_filter.dart';

// policy: allow-public-api shared trend selector used by insights UI and tests.
enum ExerciseTrendType { volume, maxWeight, frequency }

class ExerciseTrendProvider implements InsightDataProvider {
  final String exerciseName;
  final ExerciseTrendType type;

  ExerciseTrendProvider(this.exerciseName, this.type);

  @override
  Future<List<InsightDataPoint>> getData({
    required String timeframe,
    required int monthsBack,
    Map<String, dynamic> filters = const {},
  }) async {
    final instances = await instancesOf(exerciseName);
    if (instances.isEmpty) {
      return [];
    }
    final slots = InsightsTimeframeResolver.slots(
      referenceDate: InsightsTimeframeResolver.referenceDate(
        instances.map((instance) => instance.date),
        DateTime.now(),
      ),
      monthsBack: monthsBack,
      weeksBack: InsightsTimeframeResolver.weeksBackFor(
        timeframe: timeframe,
        monthsBack: monthsBack,
      ),
      grouping: InsightsService.getGroupingForTimeframe(timeframe),
    );
    final points = trendOf(type, instances, slots);
    if (type == ExerciseTrendType.frequency) {
      return points;
    }
    return [
      for (final point in points)
        InsightDataPoint(
          date: point.date,
          value: UserService.instance.displayWeight(point.value),
        ),
    ];
  }

  // policy: allow-public-api shared with ExerciseInsightsProvider.
  /// Every time the exercise was done, across the whole history. Only
  /// completed sets count.
  static Future<List<ExerciseInstance>> instancesOf(String slug) async {
    final workouts = await InsightsService.instance.getWorkouts();
    final wanted = slug.toLowerCase();
    return [
      for (final workout in WorkoutFilter.completed(workouts))
        for (final exercise in workout.exercises)
          if (exercise.exerciseSlug.toLowerCase() == wanted &&
              exercise.sets.any((set) => set.isCompleted))
            ExerciseInstance.fromSets(
              workout.startedAt!,
              exercise.sets.where((set) => set.isCompleted).toList(),
            ),
    ];
  }

  // policy: allow-public-api shared with ExerciseInsightsProvider.
  static List<InsightDataPoint> trendOf(
    ExerciseTrendType type,
    List<ExerciseInstance> instances,
    List<InsightsSlot> slots,
  ) {
    // The best weight never goes down, so it starts at the best before.
    var best = instances
        .where((instance) => instance.date.isBefore(slots.first.start))
        .fold(0.0, (best, instance) => max(best, instance.maxWeight));
    final points = <InsightDataPoint>[];
    for (final slot in slots) {
      final inSlot = instances.where((i) => slot.contains(i.date));
      best = inSlot.fold(best, (best, i) => max(best, i.maxWeight));
      final value = switch (type) {
        ExerciseTrendType.volume => inSlot.fold(
          0.0,
          (sum, instance) => sum + instance.totalWeight,
        ),
        ExerciseTrendType.frequency => inSlot.length.toDouble(),
        ExerciseTrendType.maxWeight => best,
      };
      points.add(InsightDataPoint(date: slot.start, value: value));
    }
    return points;
  }
}
