import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/mood.dart';
import 'package:zenith/domain/mood_changes.dart';
import 'package:zenith/features/mood/mood_texts.dart';
import 'package:zenith/features/mood/mood_view.dart';

import '../../helpers/mood_history.dart';

final _all = moodList([(14, 2), (13, 2), (6, 4), (5, 5), (0, 4)]);
final _span = moodSpan(
  Timeframe.weeks4,
  _all,
  first: _all.first.at,
  today: moodToday,
);

void main() {
  test('one mood says how often and when most', () {
    final view = MoodView()..toggle(4);

    final head = moodHeadline(_all, _span, view);
    expect(head.title, '2 × good');
    expect(head.note, 'spread out');
  });

  test('a picked column compares with the one before', () {
    final view = MoodView()..choose(MoodPick.column(_span.bins.last));

    expect(moodHeadline(_all, _span, view).title, 'Tue 22 Dec');
    expect(pickedMoods(_all, _span, view), hasLength(1));
    expect(moodHeadline(_all, _span, view).note, 'Push day, good');
  });

  test('several in a column are counted', () {
    final week = moodSpan(
      Timeframe.months6,
      _all,
      first: moodAgo(100),
      today: moodToday,
    );
    final view = MoodView()..choose(MoodPick.column(week.bins.last));

    expect(
      moodHeadline(_all, week, view).note,
      '3 workouts, brighter than the week before',
    );
  });

  test('a picked column follows a mood that is changed later', () {
    MoodSpan weeks(List<MoodEntry> moods) => moodSpan(
      Timeframe.months6,
      moods,
      first: moodAgo(100),
      today: moodToday,
    );
    final view = MoodView()..choose(MoodPick.column(weeks(_all).bins.last));
    final darker = moodList([(14, 4), (13, 4), (6, 1), (5, 1), (0, 1)]);

    expect(
      moodHeadline(darker, weeks(darker), view).note,
      '3 workouts, darker than the week before',
    );
  });

  test('a change names its time', () {
    final view = MoodView()
      ..choose(
        MoodPick.change(
          MoodChange(MoodChangeKind.darkest, moodAgo(14, 0), moodAgo(13, 0)),
        ),
      );

    final head = moodHeadline(_all, _span, view);
    expect(head.title, 'Darkest stretch');
    expect(head.note, startsWith('2 workouts, '));
  });
}
