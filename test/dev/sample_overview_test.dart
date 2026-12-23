import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/dev/sample_data.dart';
import 'package:zenith/dev/sample_overview.dart';
import 'package:zenith/domain/insights.dart';

void main() {
  late SampleData data;

  setUp(() => data = SampleData(now: () => DateTime(2026, 12, 22)));

  test('nothing gives empty reports', () {
    final time = sampleWorkoutTime(data);

    expect((time.totalWorkouts, time.averageMinutes), (0, 0));
    expect(sampleBodyWeight(data, Timeframe.days7).latestKg, isNull);
    expect(sampleAchievements(data).records, isEmpty);
    expect(sampleAchievements(data).workouts.single.reachedOn, isNull);
  });

  test('the week starts on Monday', () {
    data
      ..loadExercises()
      ..loadPlans()
      ..loadHistory();

    expect(sampleDoneThisWeek(data.history, DateTime(2026, 12, 20)), 3);
    expect(sampleDoneThisWeek(data.history, data.today), 1);
  });

  test('the first workout with an exercise is no new best', () {
    data
      ..loadExercises()
      ..loadPlans()
      ..loadHistory();

    final summary = sampleSummary(data, data.history.last);

    expect(summary.newBests, isEmpty);
    expect(summary.changes.every((c) => c.isFirstTime), isTrue);
    expect(summary.doneThisWeek, 1);
    expect(summary.comparedWith, isNull);
  });
}
