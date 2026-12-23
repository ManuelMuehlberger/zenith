import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/features/history/workout_time_data.dart';

import 'history_harness.dart';

void main() {
  test('counts the workouts of the same weeks as the minutes', () {
    final data = WorkoutTimeData.read(sampleStores());

    expect(data.mondays, hasLength(data.report.minutesByWeek.length));
    expect(data.mondays.last, DateTime(2026, 12, 21));
    // Only Leg day of yesterday.
    expect(data.workoutsByWeek.last, 1);
    expect(data.averageMinutes(data.mondays.length - 1), 56);
    expect(data.averageMinutes(null), data.report.averageMinutes);
  });

  test('a week without workouts has no average', () {
    final stores = sampleStores(SampleVariant.empty);
    add(stores, id: 'a', at: DateTime(2026, 12, 21, 9));

    final data = WorkoutTimeData.read(stores);

    expect(data.averageMinutes(0), 0);
  });
}
