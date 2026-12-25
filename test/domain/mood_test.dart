import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/mood.dart';
import 'package:zenith/domain/periods.dart';

import '../helpers/mood_history.dart';

void main() {
  test('takes only rated workouts, oldest first', () {
    final entries = moodEntries([
      ratedWorkout(0, 5),
      ratedWorkout(1, null),
      ratedWorkout(2, 9),
    ]);

    expect(entries.map((e) => e.mood), [5, 5]);
    expect(entries.first.day, DateTime(2026, 12, 20));
  });

  MoodSpan span(Timeframe frame, List<(int, int)> rated, [int? first]) =>
      moodSpan(
        frame,
        moodList(rated),
        first: moodAgo(first ?? rated.first.$1),
        today: moodToday,
      );

  test('7 days are days, today included, without the eighth', () {
    final week = span(Timeframe.days7, [(7, 1), (6, 2), (0, 4)]);

    expect(week.unit, MoodUnit.day);
    expect(week.days, 7);
    expect(week.entries, [1, 2]);
    expect(week.bins.map((b) => b.mean), [2, 4]);
  });

  test('6 months are weeks counted back from today', () {
    final months = span(Timeframe.months6, [(200, 1), (8, 2), (7, 4), (0, 5)]);

    expect(months.unit, MoodUnit.week);
    expect(months.days, 182);
    expect(months.bins.map((b) => b.entries.length), [2, 1]);
    expect(months.bins.first.mean, 3);
    expect(months.bins.last.to, DateTime(2026, 12, 22));
  });

  test('a long history is cut into months, then quarters', () {
    final two = span(Timeframe.all, longMoods());
    final five = span(Timeframe.all, longMoods(1800));

    expect(two.unit, MoodUnit.month);
    expect(two.bins.first.period, PeriodUnit.month);
    expect(five.bins.first.period, PeriodUnit.quarter);
  });

  test('a shorter history starts with the first workout', () {
    final all = span(Timeframe.months6, [(10, 3), (0, 3)]);

    expect(all.days, 11);
    expect(all.unit, MoodUnit.day);
  });

  test('a timeframe without moods has no columns', () {
    final none = span(Timeframe.days7, [(40, 3)]);

    expect(none.entries, isEmpty);
    expect(none.bins, isEmpty);
    expect(moodMean(moodList([(1, 3)]), const []), 0);
  });
}
