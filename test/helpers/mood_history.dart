import 'package:flutter/foundation.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/history.dart';
import 'package:zenith/domain/mood.dart';
import 'package:zenith/domain/stores.dart';

/// Tuesday, 22 December 2026.
final moodToday = DateTime(2026, 12, 22, 18);

DateTime moodAgo(int days, [int hour = 17]) =>
    DateTime(moodToday.year, moodToday.month, moodToday.day - days, hour);

/// A workout [ago] days back, rated [mood].
PastWorkout ratedWorkout(int ago, int? mood, {int? hour}) => PastWorkout(
  id: 'w$ago-$hour',
  name: 'Push day',
  style: CoverStyle.mosaic,
  color: CoverColor.orange,
  // Without an hour, in the morning, at midday or in the evening.
  startedAt: moodAgo(ago, hour ?? const [8, 13, 18][ago % 3]),
  minutes: 40,
  exercises: const [],
  mood: mood,
);

/// Oldest first, from days back and mood.
List<MoodEntry> moodList(List<(int, int)> rated) => moodEntries([
  for (final (ago, mood) in rated.reversed) ratedWorkout(ago, mood),
]);

/// Two years of three workouts a week: brighter at the end, dark in the middle.
List<(int, int)> longMoods([int days = 720]) => [
  for (var ago = days; ago >= 0; ago--)
    if (ago % 7 case 0 || 2 || 4)
      (
        ago,
        ago < 90
            ? 4 + ago % 2
            : ago > 300 && ago < 400
            ? 2
            : 3 + (ago % 3) - 1,
      ),
];

class FakeHistory extends ChangeNotifier implements HistoryStore {
  FakeHistory(List<(int, int?)> rated)
    : workouts = [
        for (final (ago, mood) in [...rated]..sort((a, b) => a.$1 - b.$1))
          ratedWorkout(ago, mood),
      ];

  @override
  List<PastWorkout> workouts;

  void change(List<PastWorkout> to) {
    workouts = to;
    notifyListeners();
  }

  @override
  Future<void> correctSets(String w, String e, List<SetEntry> sets) async {}

  @override
  Future<void> saveMood(String id, {int? mood, String note = ''}) async {}

  @override
  Future<void> saveMinutes(String id, int minutes) async {}

  @override
  Future<Undo> delete(String id) async => () async {};
}

AppStores moodStores(List<(int, int?)> rated) {
  final sample = SampleStores(
    variant: SampleVariant.empty,
    now: () => moodToday,
  );
  return AppStores(
    profile: sample.profile,
    exercises: sample.exercises,
    plans: sample.plans,
    session: sample.session,
    history: FakeHistory(rated),
    insights: sample.insights,
    backup: sample.backup,
    now: sample.now,
  );
}
