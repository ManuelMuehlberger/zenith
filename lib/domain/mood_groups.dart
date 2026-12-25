/// The mood by weekday and by time of day, against the usual mood of the
/// timeframe.
library;

import 'mood.dart';

/// Below this many rated workouts in the span there are no groups.
const moodGroupsFrom = 20;

/// The workouts a group needs to say anything.
const moodGroupWorkouts = 3;

/// From this difference a group is named as brightest or darkest.
const _named = 0.2;

/// Morning ends before 11, midday before 16.
const _midday = 11;
const _evening = 16;

enum MoodGroupKind { weekday, timeOfDay }

class MoodGroup {
  const MoodGroup({
    required this.kind,
    required this.differences,
    this.brightest,
    this.darkest,
  });
  final MoodGroupKind kind;

  /// From the usual, one for each weekday from Monday, or for morning, midday
  /// and evening. Null where there are too few workouts.
  final List<double?> differences;

  /// Places in [differences], null when nothing stands out.
  final int? brightest;
  final int? darkest;
}

int moodTimeOfDay(DateTime at) => at.hour < _midday
    ? 0
    : at.hour < _evening
    ? 1
    : 2;

List<MoodGroup> moodGroups(List<MoodEntry> all, MoodSpan span) => [
  ?_group(all, span, MoodGroupKind.weekday, 7, (at) => at.weekday - 1),
  ?_group(all, span, MoodGroupKind.timeOfDay, 3, moodTimeOfDay),
];

MoodGroup? _group(
  List<MoodEntry> all,
  MoodSpan span,
  MoodGroupKind kind,
  int count,
  int Function(DateTime at) groupOf,
) {
  if (span.entries.length < moodGroupsFrom) return null;
  final usual = moodMean(all, span.entries);
  final differences = <double?>[];
  for (var i = 0; i < count; i++) {
    final places = span.entries.where((p) => groupOf(all[p].at) == i).toList();
    differences.add(
      places.length < moodGroupWorkouts ? null : moodMean(all, places) - usual,
    );
  }
  final known = [
    for (var i = 0; i < count; i++)
      if (differences[i] != null) i,
  ];
  if (known.length < 2) return null;
  var high = known.first;
  var low = known.first;
  for (final i in known) {
    if (differences[i]! > differences[high]!) high = i;
    if (differences[i]! < differences[low]!) low = i;
  }
  return MoodGroup(
    kind: kind,
    differences: differences,
    brightest: differences[high]! >= _named ? high : null,
    darkest: differences[low]! <= -_named ? low : null,
  );
}
