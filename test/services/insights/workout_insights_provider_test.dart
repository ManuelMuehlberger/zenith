import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/insights/workout_insights_provider.dart';
import 'package:zenith/services/insights_service.dart';

import '../../helpers/test_database.dart';

void main() {
  tearDown(InsightsService.instance.reset);

  test('totals, averages and trends cover the same period', () async {
    InsightsService.instance.setWorkoutsProvider(
      () async => [
        for (final day in [
          DateTime(2026, 4, 30),
          DateTime(2026, 5, 2),
          DateTime(2026, 5, 11),
        ])
          completedWorkout(
            day,
            exercises: [
              exerciseWith([done(10, 50), unticked(10, 500)]),
            ],
          ),
      ],
    );

    final insights = await WorkoutInsightsProvider().getData(
      timeframe: '1M',
      monthsBack: 1,
    );

    expect(insights.totalWorkouts, 2);
    expect(insights.totalHours, 2);
    expect(insights.totalWeight, 1000);
    expect(insights.averageWorkoutDuration, 1);
    expect(insights.averageWeightPerWorkout, 500);
    expect(insights.trendWorkouts, hasLength(11));
    expect(insights.trendWeight.last.value, 500);
    expect(insights.trendHours[1].value, 1);
  });

  test('an empty history has empty slots and no averages', () async {
    InsightsService.instance.setWorkoutsProvider(() async => []);

    final insights = await WorkoutInsightsProvider().getData(
      timeframe: '1W',
      monthsBack: 1,
    );

    expect(insights.totalWorkouts, 0);
    expect(insights.averageWorkoutDuration, 0);
    expect(insights.trendWorkouts.map((point) => point.value), [
      for (var i = 0; i < 7; i++) 0,
    ]);
  });
}
