import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/dev/sample_data.dart';
import 'package:zenith/dev/sample_strength.dart';
import 'package:zenith/domain/insights.dart';

void main() {
  test('days are counted by the calendar', () {
    final today = DateTime(2026, 3, 30);

    expect(daysAgo(DateTime(2026, 3, 29, 23), today), 1);
    expect(daysAgo(today, today), 0);
  });

  test('without known numbers the gain is counted', () {
    final data = SampleData(now: () => DateTime(2026, 12, 22))
      ..loadExercises()
      ..loadPlans()
      ..loadHistory();

    final report = sampleStrength(data, null, frame: Timeframe.days7);

    expect(report.exercises, hasLength(12));
    expect(report.gainPercent, closeTo(2.97, .05));
    expect(report.together.first.percent, 0);
    expect(report.together.last.percent, greaterThan(50));
  });
}
