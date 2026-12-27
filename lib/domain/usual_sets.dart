import 'dart:math';

import 'exercise.dart';
import 'history.dart';
import 'plan.dart';
import 'similarity.dart';

// How someone usually does an exercise. One that is added to a workout, planned
// or running, starts with that.

/// The sets and the rest an added exercise starts with.
// policy: allow-public-api what [usualSets] answers.
typedef UsualSets = ({List<SetEntry> sets, int restSeconds});

/// What an exercise starts with when nothing is known.
const _newSets = 3;
const _newReps = 10;
const _newCardioSeconds = 600;

const _mostSets = 10;
const _mostReps = 50;
const _restStep = 15;
const _longestRest = 600;

/// How far back it looks: so many times of an exercise, none older than this.
const _mostTimes = 10;
const _oldestDays = 365;

/// A time counts half after this many newer ones, and after this many days.
const _halfTimes = 3;
const _halfDays = 60;

/// So many similar exercises speak for one, each done often enough.
const _closest = 4;
const _enoughTimes = 3;

/// The workouts it takes to speak of a habit over all exercises.
const _enoughWorkouts = 5;

/// One time an exercise was done, and how much it says.
typedef _Time = ({List<SetEntry> sets, int? rest, double weight});

/// 3 sets of 10, or 10 minutes: what [exercise] starts with when nothing is
/// known, and what one that is switched in gets.
// policy: allow-public-api also for an exercise that is swapped in.
List<SetEntry> plainSets(
  ExerciseInfo exercise, {
  double kg = 0,
  int level = 0,
}) => List.unmodifiable(
  exercise.kind == ExerciseKind.cardio
      ? [SetEntry.cardio(seconds: _newCardioSeconds, level: level)]
      : List.filled(_newSets, SetEntry.strength(reps: _newReps, kg: kg)),
);

/// How the person does [exercise], from [history], newest first. The first of
/// these with enough to go on answers:
///
/// 1. The last times of this exercise, from two on.
/// 2. Those of the most similar exercises, with the one time of this one.
/// 3. The habit over all strength exercises.
/// 4. [plainSets].
///
/// Cardio goes by its own times only. The rest is that of the exercise, from the
/// history or else from [plans], then that of the sets above, then [usualRest].
/// The normal sets get [kg], warm-ups and wind-downs none, which means their
/// own of last time. [newLevel] is the level of cardio never done.
// policy: allow-public-api used wherever an exercise is added.
UsualSets usualSets(
  ExerciseInfo exercise, {
  required List<PastWorkout> history,
  required DateTime today,
  required int usualRest,
  Iterable<WorkoutPlan> plans = const [],
  double kg = 0,
  int newLevel = 0,
}) {
  final own = _timesOf(exercise.id, history, today);
  if (exercise.kind == ExerciseKind.cardio) {
    return (
      sets: own.isEmpty
          ? plainSets(exercise, level: newLevel)
          : List.unmodifiable([_cardio(own)]),
      restSeconds: usualRest,
    );
  }
  var from = own;
  if (own.length < 2) from = _similar(exercise, own, history, today);
  if (from.isEmpty) from = _habit(history, today);
  final rest =
      _usualRest(own) ??
      _planRest(exercise.id, plans) ??
      _usualRest(from) ??
      usualRest;
  return (
    sets: from.isEmpty ? plainSets(exercise, kg: kg) : _sets(from, kg),
    restSeconds: ((rest / _restStep).round() * _restStep).clamp(
      0,
      _longestRest,
    ),
  );
}

int _daysAgo(PastWorkout workout, DateTime today) =>
    max(0, today.difference(workout.startedAt).inDays);

/// How much the time [index] back counts, [days] ago.
double _recency(int index, int days) =>
    pow(0.5, index / _halfTimes + days / _halfDays).toDouble();

/// What [done], the entries of one exercise in one workout, say. Null without a
/// logged normal set. A workout in which it was broken off counts half.
_Time? _timeOf(Iterable<PastExercise> done, double weight) {
  final sets = [for (final entry in done) ...entry.sets];
  final logged = measuredSets(sets).length;
  if (logged == 0) return null;
  final planned = done.fold(0, (sum, entry) => sum + (entry.plannedSets ?? 0));
  return (
    sets: sets,
    rest: done.map((entry) => entry.restSeconds).nonNulls.firstOrNull,
    weight: logged < planned ? weight / 2 : weight,
  );
}

/// The last times of the exercise [id], newest first.
List<_Time> _timesOf(String id, List<PastWorkout> history, DateTime today) {
  final times = <_Time>[];
  for (final workout in history) {
    final days = _daysAgo(workout, today);
    if (times.length == _mostTimes || days > _oldestDays) break;
    final time = _timeOf(
      workout.exercises.where((done) => done.exercise.id == id),
      _recency(times.length, days),
    );
    if (time != null) times.add(time);
  }
  return times;
}

/// The times of the strength exercises most like [exercise], each exercise
/// weighing as much as it is alike, and with them the one time [own] may have.
List<_Time> _similar(
  ExerciseInfo exercise,
  List<_Time> own,
  List<PastWorkout> history,
  DateTime today,
) {
  final found = <String, ({double like, List<_Time> times})>{};
  for (final workout in history) {
    final days = _daysAgo(workout, today);
    if (days > _oldestDays) break;
    for (final done in workout.exercises) {
      final other = done.exercise;
      if (other.id == exercise.id || other.kind != ExerciseKind.strength) {
        continue;
      }
      final like = likeness(exercise, other);
      if (like <= 0) continue;
      final times = found
          .putIfAbsent(other.id, () => (like: like, times: <_Time>[]))
          .times;
      if (times.length == _mostTimes) continue;
      final time = _timeOf([done], _recency(times.length, days));
      if (time != null) times.add(time);
    }
  }
  // The most recently done one comes first among those alike.
  final often = [
    for (final (index, entry) in found.values.indexed)
      if (entry.times.length >= _enoughTimes) (index: index, entry: entry),
  ];
  often.sort((a, b) {
    final order = b.entry.like.compareTo(a.entry.like);
    return order != 0 ? order : a.index.compareTo(b.index);
  });
  return [
    if (own.isNotEmpty) ..._sharing(own, likeness(exercise, exercise)),
    for (final (index: _, :entry) in often.take(_closest))
      ..._sharing(entry.times, entry.like),
  ];
}

/// [times] with weights that make [like] together.
List<_Time> _sharing(List<_Time> times, double like) {
  final sum = times.fold(0.0, (sum, time) => sum + time.weight);
  return [
    for (final time in times)
      (sets: time.sets, rest: time.rest, weight: time.weight * like / sum),
  ];
}

/// Every strength exercise of the last workouts, empty if there are too few.
List<_Time> _habit(List<PastWorkout> history, DateTime today) {
  final times = <_Time>[];
  var workouts = 0;
  for (final workout in history) {
    final days = _daysAgo(workout, today);
    if (workouts == _mostTimes || days > _oldestDays) break;
    final weight = _recency(workouts, days);
    final found = [
      for (final done in workout.exercises)
        if (done.exercise.kind == ExerciseKind.strength)
          ?_timeOf([done], weight),
    ];
    if (found.isEmpty) continue;
    workouts++;
    times.addAll(found);
  }
  return workouts < _enoughWorkouts ? const [] : times;
}

/// The value with the most weight, the first one of a tie, so the newer one.
int? _most(Iterable<(int, double)> values) {
  final weights = <int, double>{};
  for (final (value, weight) in values) {
    weights[value] = (weights[value] ?? 0) + weight;
  }
  int? best;
  for (final MapEntry(:key, :value) in weights.entries) {
    if (best == null || value > weights[best]!) best = key;
  }
  return best;
}

/// The weighted median, which is always one of the values.
int? _median(List<(int, double)> values) {
  values.sort((a, b) => a.$1.compareTo(b.$1));
  final half = values.fold(0.0, (sum, v) => sum + v.$2) / 2;
  var sum = 0.0;
  for (final (value, weight) in values) {
    sum += weight;
    if (sum >= half) return value;
  }
  return values.lastOrNull?.$1;
}

int? _usualRest(List<_Time> times) => _most([
  for (final time in times)
    if (time.rest case final rest?) (rest, time.weight),
]);

/// The rest the workouts that hold the exercise [id] plan for it.
int? _planRest(String id, Iterable<WorkoutPlan> plans) => _most([
  for (final plan in plans)
    for (final planned in plan.exercises)
      if (planned.exercise.id == id) (planned.restSeconds, 1.0),
]);

/// Warm-ups, as many normal sets as usual, then wind-downs.
List<SetEntry> _sets(List<_Time> times, double kg) {
  final count = _most([
    for (final time in times) (measuredSets(time.sets).length, time.weight),
  ])!.clamp(1, _mostSets);
  return List.unmodifiable([
    ..._extras(times, SetKind.warmUp),
    for (final reps in _repsOf(times, count))
      SetEntry.strength(reps: reps, kg: kg),
    ..._extras(times, SetKind.windDown),
  ]);
}

/// -1 where the reps go down from set to set, 1 where they go up, 0 where they
/// are about the same or go neither way.
int _trend(List<int> reps) {
  if (reps.length < 2) return 0;
  final change = reps.last - reps.first;
  if (change.abs() < 2) return 0;
  for (var i = 1; i < reps.length; i++) {
    if ((reps[i] - reps[i - 1]) * change.sign < 0) return 0;
  }
  return change.sign;
}

/// The reps of [count] normal sets. Who mostly goes down or up gets that, set by
/// set, else one number for all.
List<int> _repsOf(List<_Time> times, int count) {
  final done = [
    for (final time in times)
      (
        reps: [for (final set in measuredSets(time.sets)) set.reps],
        weight: time.weight,
      ),
  ];
  var all = 0.0;
  final going = {-1: 0.0, 1: 0.0};
  for (final (:reps, :weight) in done) {
    if (reps.length < 2) continue;
    all += weight;
    final trend = _trend(reps);
    if (trend != 0) going[trend] = going[trend]! + weight;
  }
  for (final MapEntry(key: way, value: share) in going.entries) {
    if (share * 2 <= all) continue;
    final pattern = done.where((time) => _trend(time.reps) == way);
    var last = _newReps;
    return [
      for (var i = 0; i < count; i++)
        last = _bounded(
          _median([
                for (final (:reps, :weight) in pattern)
                  if (i < reps.length) (reps[i], weight),
              ]) ??
              last,
        ),
    ];
  }
  // Each time counts the same, however many sets it had.
  final one = _median([
    for (final (:reps, :weight) in done)
      for (final value in reps)
        if (value > 0) (value, weight / reps.length),
  ]);
  return List.filled(count, _bounded(one ?? _newReps));
}

int _bounded(int reps) => reps.clamp(1, _mostReps);

/// The warm-ups or wind-downs: only where they were there in two thirds of the
/// weight and often enough, then as many as usual with their usual reps.
List<SetEntry> _extras(List<_Time> times, SetKind kind) {
  final having = [
    for (final time in times)
      (
        reps: [
          for (final set in time.sets)
            if (set.kind == kind) set.reps,
        ],
        weight: time.weight,
      ),
  ];
  final total = having.fold(0.0, (sum, time) => sum + time.weight);
  having.removeWhere((time) => time.reps.isEmpty);
  final share = having.fold(0.0, (sum, time) => sum + time.weight);
  if (having.length < _enoughTimes || share * 3 < total * 2) return const [];
  final count = _most([
    for (final time in having) (time.reps.length, time.weight),
  ])!.clamp(1, _mostSets);
  return [
    for (var i = 0; i < count; i++)
      SetEntry.strength(
        reps: _bounded(
          _median([
            for (final (:reps, :weight) in having)
              if (i < reps.length) (reps[i], weight),
          ])!,
        ),
        kg: 0,
        kind: kind,
      ),
  ];
}

/// The usual time and level.
SetEntry _cardio(List<_Time> times) => SetEntry.cardio(
  seconds: _median([
    for (final time in times)
      (time.sets.fold(0, (sum, set) => sum + set.seconds), time.weight),
  ])!,
  level:
      _median([
        for (final time in times)
          for (final set in time.sets)
            if (set.level > 0) (set.level, time.weight),
      ]) ??
      0,
);
