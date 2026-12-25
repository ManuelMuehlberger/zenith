import 'dart:math';

import '../../domain/calendar.dart';
import '../../domain/history.dart';
import '../../domain/insights.dart';
import '../../domain/mood.dart';
import '../../domain/muscle.dart';
import '../../domain/profile.dart';
import '../../domain/stores.dart';
import '../../domain/wording.dart';

/// The most weeks of dots the six months show.
const _dotWeeks = 26;

/// Workouts of the calendar weeks with dots and their average per week.
typedef WeekCounts = ({List<int> weeks, int workouts, double perWeek});

/// The largest step forward of the last 7 days, `Lat pulldown` and `+2.5 kg`.
typedef Gain = ({String name, String change});

/// Everything the overview shows. Read once for each change, so that no card
/// asks the stores while it is built or animated.
class InsightsData {
  InsightsData._({
    required this.today,
    required this.frame,
    required this.hasHistory,
    required this.firstWeek,
    required this.unit,
    required this.workouts,
    required this.volume,
    required this.strength,
    required this.weight,
    required this.topGain,
    required this.dots,
    this.lifetime,
    this.moods = const [],
    this.firstWorkout,
  });

  factory InsightsData.read(AppStores stores, Timeframe chosen) {
    final now = stores.now();
    final today = DateTime(now.year, now.month, now.day);
    final history = stores.history.workouts;
    // Newest first, so the last one is where it all began.
    final age = history.isEmpty
        ? 0
        : daysBetween(history.last.startedAt, today);
    final firstWeek = history.isNotEmpty && age < 7;
    // A longer timeframe says nothing before there is a week to compare, only
    // "All" is there from the first workout on.
    final frame = history.isEmpty || (firstWeek && chosen != Timeframe.all)
        ? Timeframe.days7
        : chosen;
    final strength = stores.insights.strength(frame);
    return InsightsData._(
      today: today,
      frame: frame,
      hasHistory: history.isNotEmpty,
      firstWeek: firstWeek,
      unit: stores.profile.profile?.unit ?? WeightUnit.kg,
      // Oldest first, as they are shown.
      workouts: [
        for (final workout in history.reversed)
          if (daysBetween(workout.startedAt, today) < daysBack(frame)) workout,
      ],
      volume: stores.insights.volume(frame),
      strength: strength,
      weight: stores.insights.bodyWeight(frame),
      topGain: frame == Timeframe.days7
          ? _topGain(stores, strength, today)
          : null,
      dots: _weeks(frame == Timeframe.months6 ? history : const [], today),
      lifetime: frame == Timeframe.all ? stores.insights.lifetime() : null,
      moods: frame == Timeframe.all ? moodEntries(history) : const [],
      firstWorkout: history.lastOrNull?.startedAt,
    );
  }

  final DateTime today;
  final Timeframe frame;
  final bool hasHistory;
  final bool firstWeek;
  final WeightUnit unit;

  /// Those of the timeframe, oldest first.
  final List<PastWorkout> workouts;
  final VolumeReport volume;
  final StrengthReport strength;
  final BodyWeightReport weight;

  /// Only read for 7 days.
  final Gain? topGain;

  /// Only read for 6 months.
  final WeekCounts dots;

  /// Only read for "All".
  final LifetimeReport? lifetime;

  /// The rated workouts, oldest first. Only read for "All".
  final List<MoodEntry> moods;

  /// Null without a workout.
  final DateTime? firstWorkout;

  int get minutes => workouts.fold(0, (sum, w) => sum + w.minutes);

  int get averageMinutes =>
      workouts.isEmpty ? 0 : (minutes / workouts.length).round();

  /// Those with less volume than usual, in display order.
  List<Muscle> get lessTrained => [
    for (final muscle in Muscle.values)
      if (volume.byMuscle[muscle]?.verdict == UsualVerdict.less) muscle,
  ];

  /// Whether any exercise with weight was done in the timeframe.
  bool get trainedStrength => strength.together.any(
    (point) => daysBetween(point.date, today) < daysBack(frame),
  );

  /// The strength curve of the timeframe only. It starts with the value it had
  /// when the timeframe began.
  List<StrengthPoint> get recentStrength {
    final start = daysBefore(today, daysBack(frame));
    final before = strength.together.where((p) => !p.date.isAfter(start));
    return [
      if (before.isNotEmpty)
        StrengthPoint(date: start, percent: before.last.percent),
      ...strength.together.where((p) => p.date.isAfter(start)),
    ];
  }

  /// The entries of the timeframe, from the one the change is measured from.
  List<BodyWeightEntry> get recentWeights {
    final since = weight.changeSince;
    return [
      for (final entry in weight.entries)
        if (since == null || !entry.date.isBefore(since)) entry,
    ];
  }
}

/// Calendar weeks from the first workout to this one, Monday to Sunday, at most
/// 26. The average is over the days of these weeks that have a history, at least
/// one week, as in the workout time.
WeekCounts _weeks(List<PastWorkout> history, DateTime today) {
  if (history.isEmpty) return (weeks: const [], workouts: 0, perWeek: 0);
  final monday = mondayOf(today);
  int back(DateTime date) => daysBetween(mondayOf(date), monday) ~/ 7;
  final count = (back(history.last.startedAt) + 1).clamp(1, _dotWeeks);
  final weeks = List.filled(count, 0);
  for (final workout in history) {
    final ago = back(workout.startedAt);
    if (ago >= 0 && ago < count) weeks[count - 1 - ago]++;
  }
  final workouts = weeks.fold(0, (sum, week) => sum + week);
  final days = min(
    daysBetween(history.last.startedAt, today),
    daysBetween(daysBefore(monday, (_dotWeeks - 1) * 7), today),
  );
  final perWeek = workouts / (max(days + 1, 7) / 7);
  return (
    weeks: weeks,
    workouts: workouts,
    perWeek: (perWeek * 10).round() / 10,
  );
}

/// Each workout of the last 7 days against the time before, for the exercise
/// whose one-rep max rose the most. The report has no such number.
Gain? _topGain(AppStores stores, StrengthReport report, DateTime today) {
  final unit = stores.profile.profile?.unit ?? WeightUnit.kg;
  Gain? top;
  var best = 0.0;
  for (final line in report.exercises) {
    if (daysBetween(line.points.last.date, today) >= 7) continue;
    // Not named as a step forward while its own numbers went down (HI5).
    if (shownEstimate(line.toKg, unit) < shownEstimate(line.fromKg, unit)) {
      continue;
    }
    final sessions = stores.insights
        .exercise(line.exercise.id, Timeframe.days7)
        .sessions;
    for (var i = 1; i < sessions.length; i++) {
      final (before, now) = (sessions[i - 1], sessions[i]);
      if (!now.inFrame || before.oneRepMaxKg <= 0) continue;
      final rise = now.oneRepMaxKg / before.oneRepMaxKg - 1;
      if (rise <= best) continue;
      final added = shownWeightChange(before.best.kg, now.best.kg, unit);
      // Two weights that look the same are no step.
      if (added <= 0 && now.best.reps <= before.best.reps) continue;
      best = rise;
      top = (
        name: line.exercise.name,
        change: added > 0
            ? '+${numberText(added)} ${unit.name}'
            : '+${countText(now.best.reps - before.best.reps, 'rep')}',
      );
    }
  }
  return top;
}
