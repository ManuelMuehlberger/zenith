import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/mood.dart';
import 'package:zenith/domain/mood_groups.dart';

import '../helpers/mood_history.dart';

List<MoodGroup> _groups(int count) {
  // Today is a Tuesday: whole weeks back are Tuesdays in the morning, one day
  // more is a Monday in the evening.
  final all = moodEntries(
    [
      for (var i = 0; i < count; i++)
        i.isEven
            ? ratedWorkout(i ~/ 2 * 7, 5, hour: 9)
            : ratedWorkout(i ~/ 2 * 7 + 1, 2, hour: 18),
    ]..sort((a, b) => b.startedAt.compareTo(a.startedAt)),
  );
  return moodGroups(
    all,
    moodSpan(Timeframe.all, all, first: all.first.at, today: moodToday),
  );
}

void main() {
  test('cuts the day at 11 and at 16', () {
    expect(
      [10, 11, 15, 16].map((h) => moodTimeOfDay(DateTime(2026, 1, 1, h))),
      [0, 1, 1, 2],
    );
  });

  test('says nothing below 20 rated workouts', () {
    expect(_groups(19), isEmpty);
  });

  test('names the brightest and darkest group against the usual', () {
    final [weekday, time] = _groups(20);

    expect(weekday.kind, MoodGroupKind.weekday);
    expect(weekday.brightest, 1);
    expect(weekday.darkest, 0);
    expect(weekday.differences[1], 1.5);
    expect(weekday.differences[2], isNull);
    expect(time.brightest, 0);
    expect(time.darkest, 2);
  });
}
