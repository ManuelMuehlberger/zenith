import 'dart:math';

import 'workout_set.dart';

// policy: allow-public-api shared grouping contract used by insights providers.
enum InsightsGrouping { day, week, month }

class WorkoutInsights {
  final int totalWorkouts;
  final double totalHours;
  final double totalWeight;
  final List<InsightDataPoint> trendWorkouts;
  final List<InsightDataPoint> trendHours;
  final List<InsightDataPoint> trendWeight;
  final double averageWorkoutDuration;
  final double averageWeightPerWorkout;
  final DateTime lastUpdated;

  WorkoutInsights({
    required this.totalWorkouts,
    required this.totalHours,
    required this.totalWeight,
    required this.trendWorkouts,
    required this.trendHours,
    required this.trendWeight,
    required this.averageWorkoutDuration,
    required this.averageWeightPerWorkout,
    required this.lastUpdated,
  });
}

class ExerciseInsights {
  final String exerciseName;
  final int totalSessions;
  final int totalSets;
  final int totalReps;
  final double totalWeight;
  final double maxWeight;
  final double averageWeight;
  final double averageReps;
  final double averageSets;
  final List<InsightDataPoint> monthlyVolume;
  final List<InsightDataPoint> monthlyMaxWeight;
  final List<InsightDataPoint> monthlyFrequency;
  final DateTime lastUpdated;

  ExerciseInsights({
    required this.exerciseName,
    required this.totalSessions,
    required this.totalSets,
    required this.totalReps,
    required this.totalWeight,
    required this.maxWeight,
    required this.averageWeight,
    required this.averageReps,
    required this.averageSets,
    required this.monthlyVolume,
    required this.monthlyMaxWeight,
    required this.monthlyFrequency,
    required this.lastUpdated,
  });

  factory ExerciseInsights.empty(String exerciseName) {
    final now = DateTime.now();
    final emptyMonthlyData = List.generate(
      6,
      (i) => InsightDataPoint(
        date: DateTime(now.year, now.month - 5 + i, 1),
        value: 0.0,
      ),
    );
    return ExerciseInsights(
      exerciseName: exerciseName,
      totalSessions: 0,
      totalSets: 0,
      totalReps: 0,
      totalWeight: 0,
      maxWeight: 0,
      averageWeight: 0,
      averageReps: 0,
      averageSets: 0,
      monthlyVolume: emptyMonthlyData,
      monthlyMaxWeight: emptyMonthlyData,
      monthlyFrequency: emptyMonthlyData,
      lastUpdated: now,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'exerciseName': exerciseName,
      'totalSessions': totalSessions,
      'totalSets': totalSets,
      'totalReps': totalReps,
      'totalWeight': totalWeight,
      'maxWeight': maxWeight,
      'averageWeight': averageWeight,
      'averageReps': averageReps,
      'averageSets': averageSets,
      'monthlyVolume': monthlyVolume.map((e) => e.toMap()).toList(),
      'monthlyMaxWeight': monthlyMaxWeight.map((e) => e.toMap()).toList(),
      'monthlyFrequency': monthlyFrequency.map((e) => e.toMap()).toList(),
      'lastUpdated': lastUpdated.millisecondsSinceEpoch,
    };
  }

  factory ExerciseInsights.fromMap(Map<String, dynamic> map) {
    return ExerciseInsights(
      exerciseName: map['exerciseName'] ?? '',
      totalSessions: map['totalSessions'] ?? 0,
      totalSets: map['totalSets'] ?? 0,
      totalReps: map['totalReps'] ?? 0,
      totalWeight: (map['totalWeight'] ?? 0.0).toDouble(),
      maxWeight: (map['maxWeight'] ?? 0.0).toDouble(),
      averageWeight: (map['averageWeight'] ?? 0.0).toDouble(),
      averageReps: (map['averageReps'] ?? 0.0).toDouble(),
      averageSets: (map['averageSets'] ?? 0.0).toDouble(),
      monthlyVolume:
          (map['monthlyVolume'] as List<dynamic>?)
              ?.map((e) => InsightDataPoint.fromMap(e as Map<String, dynamic>))
              .toList() ??
          [],
      monthlyMaxWeight:
          (map['monthlyMaxWeight'] as List<dynamic>?)
              ?.map((e) => InsightDataPoint.fromMap(e as Map<String, dynamic>))
              .toList() ??
          [],
      monthlyFrequency:
          (map['monthlyFrequency'] as List<dynamic>?)
              ?.map((e) => InsightDataPoint.fromMap(e as Map<String, dynamic>))
              .toList() ??
          [],
      lastUpdated: DateTime.fromMillisecondsSinceEpoch(map['lastUpdated'] ?? 0),
    );
  }
}

class ExerciseInstance {
  final DateTime date;
  final double totalWeight;
  final int totalReps;
  final double maxWeight;
  final int totalSets;

  ExerciseInstance({
    required this.date,
    required this.totalWeight,
    required this.totalReps,
    required this.maxWeight,
    required this.totalSets,
  });

  /// Sums up the [sets] done on [date].
  factory ExerciseInstance.fromSets(DateTime date, List<WorkoutSet> sets) =>
      ExerciseInstance(
        date: date,
        totalWeight: sets.fold(
          0,
          (sum, set) => sum + (set.actualWeight ?? 0) * (set.actualReps ?? 0),
        ),
        totalReps: sets.fold(0, (sum, set) => sum + (set.actualReps ?? 0)),
        maxWeight: sets.fold(
          0,
          (best, set) => max(best, set.actualWeight ?? 0),
        ),
        totalSets: sets.length,
      );
}

class InsightDataPoint {
  final DateTime date;
  final double value;
  final double? minValue;
  final double? maxValue;
  final int? count;

  InsightDataPoint({
    required this.date,
    required this.value,
    this.minValue,
    this.maxValue,
    this.count,
  });

  Map<String, dynamic> toMap() {
    return {
      'date': date.millisecondsSinceEpoch,
      'value': value,
      if (minValue != null) 'minValue': minValue,
      if (maxValue != null) 'maxValue': maxValue,
      if (count != null) 'count': count,
    };
  }

  factory InsightDataPoint.fromMap(Map<String, dynamic> map) {
    return InsightDataPoint(
      date: DateTime.fromMillisecondsSinceEpoch(map['date'] ?? 0),
      value: (map['value'] ?? 0.0).toDouble(),
      minValue: map['minValue'] != null
          ? (map['minValue'] as num).toDouble()
          : null,
      maxValue: map['maxValue'] != null
          ? (map['maxValue'] as num).toDouble()
          : null,
      count: map['count'] as int?,
    );
  }
}
