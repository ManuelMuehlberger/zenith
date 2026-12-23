import '../domain/exercise.dart';
import '../domain/history.dart';
import '../domain/insights.dart';
import '../domain/muscle.dart';
import '../domain/plan.dart';
import 'sample_data.dart';
import 'sample_strength.dart';

/// The Monday of the week of [date].
DateTime _monday(DateTime date) =>
    DateTime(date.year, date.month, date.day - date.weekday + 1);

/// Workouts from Monday up to [day].
// policy: allow-public-api shared with the sample insights.
int sampleDoneThisWeek(List<PastWorkout> history, DateTime day) => history
    .where(
      (w) =>
          _monday(w.startedAt) == _monday(day) &&
          daysAgo(w.startedAt, day) >= 0,
    )
    .length;

// policy: allow-public-api body weight of the sample insights.
BodyWeightReport sampleBodyWeight(SampleData data, Timeframe frame) {
  final entries = List<BodyWeightEntry>.unmodifiable(data.bodyWeights);
  if (entries.length < 2) {
    return BodyWeightReport(entries: entries, latestKg: entries.lastOrNull?.kg);
  }
  final since = entries.lastWhere(
    (e) => daysAgo(e.date, data.today) >= frame.blocks * 7,
    orElse: () => entries.first,
  );
  return BodyWeightReport(
    entries: entries,
    latestKg: entries.last.kg,
    changeKg: entries.last.kg - since.kg,
    changeSince: since.date,
  );
}

int _average(Iterable<int> minutes) => minutes.isEmpty
    ? 0
    : (minutes.fold(0, (sum, m) => sum + m) / minutes.length).round();

// policy: allow-public-api workout time of the sample insights.
WorkoutTimeReport sampleWorkoutTime(SampleData data) {
  final history = data.history;
  final weeks = history.isEmpty
      ? 1.0
      : (daysAgo(history.last.startedAt, data.today) + 1) / 7;
  final byWeek = List.filled(13, 0);
  var recent = 0;
  for (final workout in history) {
    final index = 12 - daysAgo(workout.startedAt, data.today) ~/ 7;
    if (index < 0 || index > 12) continue;
    byWeek[index] += workout.minutes;
    recent++;
  }
  final names = {for (final workout in history) workout.name};
  return WorkoutTimeReport(
    totalWorkouts: history.length,
    perWeek: (history.length / (weeks < 1 ? 1 : weeks) * 10).round() / 10,
    averageMinutes: _average(history.map((w) => w.minutes)),
    recentWorkouts: recent,
    recentMinutes: byWeek.fold(0, (sum, minutes) => sum + minutes),
    minutesByWeek: List.unmodifiable(byWeek),
    averageByName: Map.unmodifiable({
      for (final name in names)
        name: _average(
          history.where((w) => w.name == name).map((w) => w.minutes),
        ),
    }),
  );
}

double _topKg(List<SetEntry> sets) =>
    sets.fold(0, (top, set) => set.kg > top ? set.kg : top);

PastExercise? _find(PastWorkout workout, String exerciseId) =>
    workout.exercises.where((e) => e.exercise.id == exerciseId).firstOrNull;

ExerciseChange _change(PastExercise now, PastExercise? before) {
  if (before == null) {
    return ExerciseChange(exercise: now, sets: now.sets, isFirstTime: true);
  }
  int reps(PastExercise e) => e.sets.fold(0, (sum, set) => sum + set.reps);
  int seconds(PastExercise e) =>
      e.sets.fold(0, (sum, set) => sum + set.seconds);
  if (now.exercise.kind == ExerciseKind.cardio) {
    return ExerciseChange(
      exercise: now,
      sets: now.sets,
      seconds: seconds(now) - seconds(before),
    );
  }
  final kg = _topKg(now.sets) - _topKg(before.sets);
  return ExerciseChange(
    exercise: now,
    sets: now.sets,
    kg: kg,
    reps: kg == 0 ? reps(now) - reps(before) : 0,
  );
}

/// The heaviest weight before [date], 0 if the exercise was never done.
double _heaviestBefore(SampleData data, String id, DateTime date) => _topKg([
  for (final workout in data.history)
    if (workout.startedAt.isBefore(date)) ...?_find(workout, id)?.sets,
]);

List<NewBest> _newBests(SampleData data, PastWorkout workout) => [
  for (final exercise in workout.exercises)
    if (_heaviestBefore(data, exercise.exercise.id, workout.startedAt)
        case final before when before > 0 && _topKg(exercise.sets) > before)
      NewBest(
        exercise: exercise.exercise,
        kg: _topKg(exercise.sets),
        previousKg: before,
        date: workout.startedAt,
      ),
];

// policy: allow-public-api the summary of the sample insights.
WorkoutSummary sampleSummary(SampleData data, PastWorkout workout) {
  final earlier = data.history
      .where((w) => w.startedAt.isBefore(workout.startedAt))
      .toList();
  final samePlan = earlier
      .where((w) => w.planId == workout.planId && w.name == workout.name)
      .toList();
  PastExercise? before(String id) =>
      [...samePlan, ...earlier].map((w) => _find(w, id)).nonNulls.firstOrNull;

  return WorkoutSummary(
    workout: workout,
    changes: List.unmodifiable([
      for (final exercise in workout.exercises)
        _change(exercise, before(exercise.exercise.id)),
    ]),
    newBests: List.unmodifiable(_newBests(data, workout)),
    // The workout counts, also before it is saved.
    doneThisWeek: sampleDoneThisWeek(earlier, workout.startedAt) + 1,
    comparedWith: samePlan.firstOrNull?.startedAt,
  );
}

Muscle? _firstMuscle(WorkoutPlan plan) =>
    plan.exercises.map((e) => e.exercise.main).nonNulls.firstOrNull;

/// Muscles that were the main one of an exercise today or yesterday.
Set<Muscle> _tired(SampleData data) => {
  for (final workout in data.history)
    if (daysAgo(workout.startedAt, data.today) <= 1)
      for (final exercise in workout.exercises) ?exercise.exercise.main,
};

// policy: allow-public-api the suggestions of the sample insights.
List<WorkoutSuggestion> sampleSuggestions(
  SampleData data,
  List<WorkoutPlan> plans,
) {
  final tired = _tired(data);
  final candidates = plans.where((plan) {
    final last = plan.lastDone;
    if (plan.folderId == null) return true;
    return last != null && daysAgo(last, data.today) <= 30;
  });
  // Never done first, then the longest ago. Tired ones behind all others.
  int rank(WorkoutPlan plan) {
    final last = plan.lastDone;
    final age = last == null ? 100000 : daysAgo(last, data.today);
    return tired.contains(_firstMuscle(plan)) ? age - 200000 : age;
  }

  final sorted = candidates.indexed.toList()
    ..sort((a, b) {
      final byRank = rank(b.$2).compareTo(rank(a.$2));
      return byRank != 0 ? byRank : a.$1.compareTo(b.$1);
    });
  return List.unmodifiable([
    for (final (index, (_, plan)) in sorted.indexed)
      WorkoutSuggestion(
        plan: plan,
        restedMuscles: index == 0 ? _rested(plan, tired) : const [],
      ),
  ]);
}

List<Muscle> _rested(WorkoutPlan plan, Set<Muscle> tired) {
  final muscles = {
    for (final planned in plan.exercises) ?planned.exercise.main,
  }.take(2).toList();
  return muscles.any(tired.contains) ? const [] : List.unmodifiable(muscles);
}

List<NewBest> _records(SampleData data) {
  final records = <String, NewBest>{};
  for (final workout in data.history) {
    for (final best in _newBests(data, workout)) {
      records.putIfAbsent(best.exercise.id, () => best);
    }
  }
  return records.values.toList()..sort((a, b) => b.date.compareTo(a.date));
}

/// All reached targets and the next open one.
List<Milestone> _milestones(
  List<int> targets,
  int current,
  DateTime? Function(int target) reachedOn,
) {
  final result = <Milestone>[];
  for (final target in targets) {
    final date = reachedOn(target);
    result.add(Milestone(target: target, current: current, reachedOn: date));
    if (date == null) break;
  }
  return List.unmodifiable(result);
}

/// Weeks in a row that reached the goal: the row so far, and when a row of
/// each length was first complete.
(int, Map<int, DateTime>) _weekRows(SampleData data) {
  final goal = data.profile?.weeklyGoal ?? 3;
  final reachedOn = <int, DateTime>{};
  if (data.history.isEmpty) return (0, reachedOn);

  var row = 0;
  var week = _monday(data.history.last.startedAt);
  final thisWeek = _monday(data.today);
  while (!week.isAfter(thisWeek)) {
    final done = data.history.reversed
        .where((w) => _monday(w.startedAt) == week)
        .toList();
    if (done.length >= goal) {
      reachedOn.putIfAbsent(++row, () => done[goal - 1].startedAt);
    } else if (week != thisWeek) {
      row = 0;
    }
    week = DateTime(week.year, week.month, week.day + 7);
  }
  return (row, reachedOn);
}

// policy: allow-public-api the achievements of the sample insights.
AchievementReport sampleAchievements(SampleData data) {
  final (row, rows) = _weekRows(data);
  final count = data.history.length;
  return AchievementReport(
    records: List.unmodifiable(_records(data)),
    weeksInARow: _milestones(const [3, 7], row, (target) => rows[target]),
    workouts: _milestones(
      const [1, 10, 50, 100, 200],
      count,
      (target) =>
          count < target ? null : data.history[count - target].startedAt,
    ),
  );
}
