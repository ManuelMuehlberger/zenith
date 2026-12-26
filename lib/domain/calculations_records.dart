import 'dart:math';

import 'calculations_milestones.dart';
import 'calendar.dart';
import 'exercise.dart';
import 'history.dart';
import 'insights.dart';
import 'plan.dart';
import 'profile.dart';
import 'wording.dart';

// Changes, new bests and achievements. Pure functions, no clock and no store.

const _weekTargets = [3, 7, 13, 26, 39, 52];
const _weekStep = 26;
const _workoutTargets = [1, 10, 25, 50, 100];
const _workoutStep = 100;

/// Smaller differences in kg come from converting units and are no change.
const _sameKg = 0.005;

List<PastWorkout> oldestFirst(Iterable<PastWorkout> history) =>
    [...history]..sort((a, b) => a.startedAt.compareTo(b.startedAt));

/// Equal items keep their order, which [List.sort] does not promise.
List<T> stableSorted<T>(Iterable<T> items, int Function(T a, T b) compare) {
  final indexed = items.indexed.toList()
    ..sort((a, b) {
      final order = compare(a.$2, b.$2);
      return order != 0 ? order : a.$1.compareTo(b.$1);
    });
  return [for (final (_, item) in indexed) item];
}

double heaviestKg(Iterable<SetEntry> sets) =>
    sets.fold(0, (top, set) => max(top, set.kg));

/// The measured sets of one exercise in [workout], also when it was in there
/// twice: no warm-ups and wind-downs.
List<SetEntry> setsOf(PastWorkout workout, String exerciseId) => [
  for (final done in workout.exercises)
    if (done.exercise.id == exerciseId) ...measuredSets(done.sets),
];

/// The time HI1 compares with: the latest of the plan [planId] that had the
/// exercise, else the latest of any workout. [earlier] is oldest first. Null
/// when it was never done.
// policy: allow-public-api one rule for the past workout and the progress page
({PastWorkout workout, List<SetEntry> sets})? lastTimeOf(
  String exerciseId,
  String? planId,
  List<PastWorkout> earlier,
) {
  ({PastWorkout workout, List<SetEntry> sets})? find(
    bool Function(PastWorkout) of,
  ) {
    for (var i = earlier.length - 1; i >= 0; i--) {
      if (!of(earlier[i])) continue;
      final sets = setsOf(earlier[i], exerciseId);
      if (sets.isNotEmpty) return (workout: earlier[i], sets: sets);
    }
    return null;
  }

  return (planId == null ? null : find((other) => other.planId == planId)) ??
      find((_) => true);
}

/// The rule of a new best (ST7): heavier than [before], also as it is written
/// (UN5), or "up from" would name the same. The first time is none.
bool isNewBest(double kg, double? before, WeightUnit unit) =>
    before != null &&
    kg > before + _sameKg &&
    shownWeightChange(before, kg, unit) > 0;

/// The heaviest weight of an exercise in [history]. Null when never done.
ExerciseBest? exerciseBest(
  List<PastWorkout> history,
  String exerciseId, {
  WeightUnit unit = WeightUnit.kg,
}) {
  final records = _Records(unit);
  oldestFirst(history).forEach(records.add);
  return records.bestOf(exerciseId);
}

/// Rules HI1, HI2 and ST7. [history] may already contain [workout]. The new
/// bests come with the largest gain first. Weights count as equal when they
/// look the same in [unit] (UN5). The milestones are those of the history up to
/// this workout, saved or not.
WorkoutSummary workoutSummary(
  List<PastWorkout> history,
  PastWorkout workout, {
  WeightUnit unit = WeightUnit.kg,
  int weeklyGoal = 3,
  List<BodyWeightEntry> bodyWeights = const [],
}) {
  final earlier = oldestFirst(
    history.where(
      (other) =>
          other.id != workout.id && other.startedAt.isBefore(workout.startedAt),
    ),
  );
  final records = _Records(unit);
  earlier.forEach(records.add);
  final week = mondayOf(workout.startedAt);
  final compared = [
    for (final done in workout.exercises)
      if (done.sets.isNotEmpty)
        (
          done,
          // Nothing is compared without a normal set.
          measuredSets(done.sets).isEmpty
              ? null
              : lastTimeOf(done.exercise.id, workout.planId, earlier),
        ),
  ];
  // Named only when every change is measured from the same day.
  final since = {
    for (final (_, last) in compared)
      if (last != null) last.workout.startedAt,
  };
  return WorkoutSummary(
    workout: workout,
    milestones: _milestonesAt(
      achievementReport(
        [...earlier, workout],
        today: workout.startedAt,
        weeklyGoal: weeklyGoal,
        bodyWeights: bodyWeights,
        unit: unit,
      ),
      workout.startedAt,
    ),
    changes: List.unmodifiable([
      for (final (done, last) in compared)
        exerciseChange(done, last?.sets ?? const [], unit),
    ]),
    newBests: List.unmodifiable(
      stableSorted<NewBest>(
        records.add(workout),
        (a, b) => (b.kg / b.previousKg).compareTo(a.kg / a.previousKg),
      ),
    ),
    doneThisWeek:
        earlier.where((other) => mondayOf(other.startedAt) == week).length + 1,
    comparedWith:
        {
              for (final day in since) DateTime(day.year, day.month, day.day),
            }.length ==
            1
        ? since.first
        : null,
  );
}

/// What [report] says was reached by the workout that started at [start].
WorkoutMilestones _milestonesAt(AchievementReport report, DateTime start) {
  List<Milestone> at(List<Milestone> all) => [
    for (final m in all)
      if (m.reachedOn == start) m,
  ];
  return WorkoutMilestones(
    workouts: at(report.workouts),
    weeksInARow: at(report.weeksInARow),
    weightLifted: at(report.weightLifted),
    timesBodyWeight: [
      for (final m in report.timesBodyWeight)
        if (m.reachedOn == start) m,
    ],
    first: report.workouts.first.reachedOn,
  );
}

/// The heaviest weight first, then the reps of as many sets as were done now.
/// Cardio compares the time. An empty [before] is the first time.
ExerciseChange exerciseChange(
  PastExercise done,
  List<SetEntry> before,
  WeightUnit unit,
) {
  if (before.isEmpty) {
    return ExerciseChange(exercise: done, sets: done.sets, isFirstTime: true);
  }
  int reps(Iterable<SetEntry> sets) =>
      sets.fold(0, (sum, set) => sum + set.reps);
  int seconds(Iterable<SetEntry> sets) =>
      sets.fold(0, (sum, set) => sum + set.seconds);
  final now = measuredSets(done.sets);
  if (done.exercise.kind == ExerciseKind.cardio) {
    return ExerciseChange(
      exercise: done,
      sets: done.sets,
      seconds: seconds(now) - seconds(before),
    );
  }
  final previous = heaviestKg(before);
  final kg = heaviestKg(now) - previous;
  final sameKg =
      kg.abs() < _sameKg ||
      shownWeightChange(previous, previous + kg, unit) == 0;
  return ExerciseChange(
    exercise: done,
    sets: done.sets,
    previousKg: previous,
    kg: sameKg ? 0 : kg,
    reps: sameKg ? reps(now) - reps(before.take(now.length)) : 0,
  );
}

/// Remembers the heaviest weight of each exercise, but none where the weight
/// helps. Feed it oldest first.
class _Records {
  _Records(this.unit);
  final WeightUnit unit;
  final Map<String, double> _heaviest = {};
  final Map<String, int> _counts = {};

  /// When the heaviest weight was first reached.
  final Map<String, DateTime> _days = {};

  ExerciseBest? bestOf(String id) {
    final kg = _heaviest[id];
    if (kg == null) return null;
    return ExerciseBest(kg: kg, date: _days[id]!, count: _counts[id] ?? 0);
  }

  /// The new bests of [workout], in the order of its exercises.
  List<NewBest> add(PastWorkout workout) {
    final bests = <NewBest>[];
    final exercises = {
      for (final done in workout.exercises)
        if (measuredSets(done.sets).isNotEmpty && !done.exercise.weightHelps)
          done.exercise.id: done.exercise,
    };
    for (final MapEntry(key: id, value: exercise) in exercises.entries) {
      final kg = heaviestKg(setsOf(workout, id));
      final before = _heaviest[id];
      final isBest = isNewBest(kg, before, unit);
      if (before == null || isBest) _days[id] = workout.startedAt;
      if (isBest) {
        bests.add(
          NewBest(
            exercise: exercise,
            kg: kg,
            previousKg: before!,
            date: workout.startedAt,
            count: _counts.update(id, (n) => n + 1, ifAbsent: () => 1),
          ),
        );
      }
      _heaviest[id] = max(kg, before ?? 0);
    }
    return bests;
  }
}

/// Rules HI3 and ST7. The current [weeklyGoal] counts for all weeks.
AchievementReport achievementReport(
  List<PastWorkout> history, {
  required DateTime today,
  required int weeklyGoal,
  required List<BodyWeightEntry> bodyWeights,
  WeightUnit unit = WeightUnit.kg,
}) {
  final past = oldestFirst(
    history.where((workout) => daysBetween(workout.startedAt, today) >= 0),
  );
  final records = _Records(unit);
  final bests = past.map(records.add).toList();
  final (row, rowReachedOn) = _weekRows(past, today, weeklyGoal);
  final count = past.length;
  // The newest workout comes first, inside it the order of its exercises.
  final newBests = [for (final ofWorkout in bests.reversed) ...ofWorkout];
  return AchievementReport(
    records: List.unmodifiable(_newestOfEach(newBests)),
    newBests: List.unmodifiable(newBests),
    newBestCount: newBests.length,
    weeksInARow: milestonesOf(
      targetsFrom(_weekTargets, _weekStep),
      row,
      (target) => rowReachedOn[target],
    ),
    workouts: milestonesOf(
      targetsFrom(_workoutTargets, _workoutStep),
      count,
      (target) => count < target ? null : past[target - 1].startedAt,
    ),
    timesBodyWeight: bodyWeightMilestones(past, bodyWeights, today: today),
    weightLifted: weightLiftedMilestones(past),
  );
}

/// The first of each exercise in [newBests], which are newest first.
Iterable<NewBest> _newestOfEach(List<NewBest> newBests) {
  final newest = <String, NewBest>{};
  for (final best in newBests) {
    newest.putIfAbsent(best.exercise.id, () => best);
  }
  return newest.values;
}

/// The weeks in a row up to now, and when a row of each length was last
/// complete: on its Sunday, or in the running week on the day of the goal.
(int, Map<int, DateTime>) _weekRows(
  List<PastWorkout> past,
  DateTime today,
  int goal,
) {
  final weeks = <DateTime, List<PastWorkout>>{};
  for (final workout in past) {
    weeks.putIfAbsent(mondayOf(workout.startedAt), () => []).add(workout);
  }
  final reachedOn = <int, DateTime>{};
  final thisWeek = mondayOf(today);
  var row = 0;
  for (
    var week = weeks.keys.firstOrNull ?? thisWeek;
    !week.isAfter(thisWeek);
    week = daysBefore(week, -7)
  ) {
    final done = weeks[week] ?? const [];
    final running = week == thisWeek;
    if (done.length >= goal) {
      reachedOn[++row] = running
          ? done[goal - 1].startedAt
          : daysBefore(week, -6);
    } else if (!running) {
      row = 0;
    }
  }
  return (row, reachedOn);
}
