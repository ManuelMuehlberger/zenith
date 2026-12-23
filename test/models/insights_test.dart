import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/models/insights.dart';

void main() {
  group('Insights models', () {
    test('ExerciseInsights survives being stored as JSON', () {
      final insights = ExerciseInsights(
        exerciseName: 'bench-press',
        totalSessions: 1,
        totalSets: 2,
        totalReps: 3,
        totalWeight: 4,
        maxWeight: 5,
        averageWeight: 6,
        averageReps: 7,
        averageSets: 8,
        monthlyVolume: [
          InsightDataPoint(
            date: DateTime(2026, 5),
            value: 9,
            minValue: 1,
            maxValue: 2,
            count: 3,
          ),
        ],
        monthlyMaxWeight: [
          InsightDataPoint(date: DateTime(2026, 6), value: 10),
        ],
        monthlyFrequency: const [],
        lastUpdated: DateTime(2026, 6, 1),
      );

      final stored = jsonDecode(jsonEncode(insights.toMap()));

      expect(ExerciseInsights.fromMap(stored).toMap(), insights.toMap());
    });

    test('ExerciseInsights.empty creates six zeroed monthly points', () {
      final insights = ExerciseInsights.empty('bench-press');

      expect(insights.exerciseName, 'bench-press');
      expect(insights.totalSessions, 0);
      expect(insights.monthlyVolume, hasLength(6));
      expect(insights.monthlyVolume.every((point) => point.value == 0), isTrue);
      expect(insights.monthlyMaxWeight, hasLength(6));
      expect(insights.monthlyFrequency, hasLength(6));
    });
  });
}
