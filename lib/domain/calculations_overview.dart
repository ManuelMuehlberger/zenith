import 'dart:math';

import 'calendar.dart';
import 'history.dart';
import 'insights.dart';
import 'muscle.dart';
import 'plan.dart';

// Pure functions, no clock and no store.

const _recentWeeks = 13;

/// Rules HI2 and HI4. The recent weeks are calendar weeks, Monday to Sunday,
/// and the running week is the last one.
WorkoutTimeReport workoutTimeReport(
  List<PastWorkout> history, {
  required DateTime today,
}) {
  final minutesByWeek = List.filled(_recentWeeks, 0);
  final recentByName = <String, List<int>>{};
  final thisWeek = mondayOf(today);
  var recentWorkouts = 0;
  var minutes = 0;
  var days = 0;
  for (final workout in history) {
    minutes += workout.minutes;
    days = max(days, daysBetween(workout.startedAt, today) + 1);
    final ago = daysBetween(mondayOf(workout.startedAt), thisWeek) ~/ 7;
    if (ago < 0 || ago >= _recentWeeks) continue;
    recentWorkouts++;
    minutesByWeek[_recentWeeks - 1 - ago] += workout.minutes;
    recentByName.putIfAbsent(workout.name, () => []).add(workout.minutes);
  }
  // Less than a week of history counts as one week.
  final weeks = max(days, 7) / 7;
  return WorkoutTimeReport(
    totalWorkouts: history.length,
    perWeek: (history.length / weeks * 10).round() / 10,
    averageMinutes: history.isEmpty ? 0 : (minutes / history.length).round(),
    recentWorkouts: recentWorkouts,
    recentMinutes: minutesByWeek.fold(0, (a, b) => a + b),
    minutesByWeek: minutesByWeek,
    averageByName: {
      for (final MapEntry(:key, :value) in recentByName.entries)
        key: (value.fold(0, (a, b) => a + b) / value.length).round(),
    },
  );
}

/// The change is measured against the last entry at or before the start of the
/// timeframe, else against the first one. A single entry has no change.
BodyWeightReport bodyWeightReport(
  List<BodyWeightEntry> entries, {
  required DateTime today,
  required Timeframe frame,
}) {
  final sorted = [...entries]..sort((a, b) => a.date.compareTo(b.date));
  if (sorted.length < 2) {
    return BodyWeightReport(entries: sorted, latestKg: sorted.firstOrNull?.kg);
  }
  final days = daysBack(frame);
  final base = sorted.lastWhere(
    (entry) => daysBetween(entry.date, today) >= days,
    orElse: () => sorted.first,
  );
  return BodyWeightReport(
    entries: sorted,
    latestKg: sorted.last.kg,
    changeKg: sorted.last.kg - base.kg,
    changeSince: base.date,
  );
}

/// Folder workouts are suggested while they were done this recently.
const _folderDays = 30;

/// Rules SU1 to SU3. [plans] come in list order.
List<WorkoutSuggestion> workoutSuggestions(
  List<WorkoutPlan> plans,
  List<PastWorkout> history, {
  required DateTime today,
}) {
  final lastDone = _lastDoneByPlan(history);
  final trained = _trainedSinceYesterday(history, today);
  DateTime? doneOn(WorkoutPlan plan) => lastDone[plan.id] ?? plan.lastDone;
  // Days since the workout was done, more than any of them when never.
  int rank(WorkoutPlan plan) {
    final done = doneOn(plan);
    return done == null ? 1 << 30 : daysBetween(done, today);
  }

  bool waits(WorkoutPlan plan) =>
      trained.contains(_mainMuscles(plan).firstOrNull);

  final filled = plans.where((plan) => plan.exercises.isNotEmpty).toList();
  final usable = filled.isEmpty ? plans : filled;
  final recent = [
    for (final plan in usable)
      if (plan.folderId == null ||
          (doneOn(plan) != null && rank(plan) <= _folderDays))
        plan,
  ];
  // After a long break with everything in folders, all of them come back.
  final candidates = recent.isEmpty ? usable : recent;
  // The index keeps the list order among equals.
  final ordered = candidates.indexed.toList()
    ..sort((a, b) {
      final (first, second) = (a.$2, b.$2);
      if (waits(first) != waits(second)) return waits(first) ? 1 : -1;
      final age = rank(second).compareTo(rank(first));
      return age != 0 ? age : a.$1.compareTo(b.$1);
    });
  return [
    for (final (index, (_, plan)) in ordered.indexed)
      WorkoutSuggestion(
        plan: plan,
        restedMuscles: index == 0 && history.isNotEmpty
            ? _rested(plan, trained)
            : const [],
      ),
  ];
}

Map<String, DateTime> _lastDoneByPlan(List<PastWorkout> history) {
  final last = <String, DateTime>{};
  for (final workout in history) {
    final id = workout.planId;
    if (id == null) continue;
    final known = last[id];
    if (known == null || workout.startedAt.isAfter(known)) {
      last[id] = workout.startedAt;
    }
  }
  return last;
}

/// The main muscles of the sets of today and yesterday.
Set<Muscle> _trainedSinceYesterday(List<PastWorkout> history, DateTime today) =>
    {
      for (final workout in history)
        if (const [0, 1].contains(daysBetween(workout.startedAt, today)))
          for (final done in workout.exercises)
            if (countedSets(done.sets).isNotEmpty) ?done.exercise.main,
    };

/// In the order of the exercises, each once.
Set<Muscle> _mainMuscles(WorkoutPlan plan) => {
  for (final planned in plan.exercises) ?planned.exercise.main,
};

/// The muscles the first card names, none if one of them is not rested.
List<Muscle> _rested(WorkoutPlan plan, Set<Muscle> trained) {
  final named = _mainMuscles(plan).take(2).toList();
  return named.any(trained.contains) ? const [] : named;
}
