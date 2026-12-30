import 'cover.dart';
import 'exercise.dart';
import 'plan.dart';
import 'profile.dart';
import 'weight_step.dart';
import 'wording.dart';

class SessionSet {
  const SessionSet({
    required this.id,
    required this.planned,
    this.logged,
    this.last,
    int? goalReps,
    this.isPrefilled = false,
    this.hasOwnWeight = false,
    this.hasOwnReps = false,
  }) : _goalReps = goalReps;
  final String id;

  /// What the set starts with, see `setStarts`. If all normal sets start with
  /// the same weight, the open ones take over a logged one. Reps are never
  /// taken over.
  final SetEntry planned;
  final int? _goalReps;

  /// Whether [planned] holds what was taken from last time, see `setStarts`.
  final bool isPrefilled;

  /// Whether the weight of [planned] was entered ahead. It then does not take
  /// over a logged one.
  final bool hasOwnWeight;

  /// Whether the reps were entered ahead. [goalReps] are those then, and the goal
  /// is no range.
  final bool hasOwnReps;

  /// The planned reps, which "Goal" names. They can be others than those the
  /// set starts with.
  int get goalReps => _goalReps ?? planned.reps;
  final SetEntry? logged;

  /// The set of the same kind and number the last time this exercise was done.
  final SetEntry? last;

  /// Planned and logged values are of one set, so they are of one kind.
  SetKind get kind => planned.kind;

  /// This set starting with [entry].
  SessionSet withPlanned(SetEntry entry) => SessionSet(
    id: id,
    planned: entry,
    logged: logged,
    last: last,
    goalReps: goalReps,
    isPrefilled: isPrefilled,
    hasOwnWeight: hasOwnWeight,
    hasOwnReps: hasOwnReps,
  );
}

class SessionExercise {
  const SessionExercise({
    required this.id,
    required this.exercise,
    required this.sets,
    required this.restSeconds,
    this.takesOverWeight = false,
    this.topReps,
  });
  final String id;
  final ExerciseInfo exercise;
  final List<SessionSet> sets;
  final int restSeconds;

  /// Whether every normal set starts with the same weight, so that the open ones
  /// take over a logged one.
  final bool takesOverWeight;

  /// The upper number of reps of an exercise that climbs.
  final int? topReps;

  bool get isDone => sets.every((set) => set.logged != null);

  List<SetKind> get kinds => [for (final set in sets) set.kind];

  SessionExercise withSets(List<SessionSet> sets) => SessionExercise(
    id: id,
    exercise: exercise,
    sets: sets,
    restSeconds: restSeconds,
    takesOverWeight: takesOverWeight,
    topReps: topReps,
  );
}

/// The effort a cardio set starts with when there is no last time.
const _defaultLevel = 5;

/// [entry] with an effort level also where none was planned, and without one if
/// [exercise] does not log it.
SetEntry cardioEntry(ExerciseInfo exercise, SessionSet set, SetEntry entry) {
  if (!exercise.logsLevel) {
    return SetEntry.cardio(seconds: entry.seconds, level: 0);
  }
  if (entry.level > 0) return entry;
  final last = set.last?.level ?? 0;
  return SetEntry.cardio(
    seconds: entry.seconds,
    level: last > 0 ? last : _defaultLevel,
  );
}

/// What a strength [set] starts with. Where no weight was planned it is that of
/// the last time, and a barbell without one starts with the empty bar.
SetEntry strengthStart(ExerciseInfo exercise, SessionSet set, WeightUnit unit) {
  final planned = set.planned;
  // What was taken from last time holds, also without a weight.
  if (planned.kg > 0 || set.isPrefilled) return planned;
  final last = set.last?.kg ?? 0;
  final bar = exercise.equipment == Equipment.barbell
      ? barWeight(unit) / weightIn(1, unit)
      : 0.0;
  return planned.copyWith(kg: last > 0 ? last : bar);
}

class RunningWorkout {
  const RunningWorkout({
    required this.id,
    required this.name,
    required this.style,
    required this.color,
    required this.startedAt,
    required this.exercises,
    required this.currentExerciseId,
    this.planId,
    this.lastLoggedAt,
    this.coverImage,
  });
  final String id;
  final String? planId;
  final String name;
  final CoverStyle style;
  final CoverColor color;
  final String? coverImage;
  final DateTime startedAt;
  final List<SessionExercise> exercises;

  /// Null only while there are no exercises.
  final String? currentExerciseId;
  final DateTime? lastLoggedAt;

  RunningWorkout withExercises(List<SessionExercise> exercises) =>
      RunningWorkout(
        id: id,
        planId: planId,
        name: name,
        style: style,
        color: color,
        coverImage: coverImage,
        startedAt: startedAt,
        exercises: exercises,
        currentExerciseId: currentExerciseId,
        lastLoggedAt: lastLoggedAt,
      );
}

/// The set that "Remove a set" takes out: the last one that is not logged. Null
/// when there is none, or when it is the only set of [exercise].
SessionSet? removableSet(SessionExercise exercise) => exercise.sets.length < 2
    ? null
    : exercise.sets.where((set) => set.logged == null).lastOrNull;

/// The exercise whose card has the break after the set [setId]: that of the set
/// while it has open ones, else the unfinished one that follows. Looking at
/// another exercise does not move the break. Without the set it is the current
/// one.
String? exerciseOfRest(RunningWorkout workout, String? setId) {
  final all = workout.exercises;
  final at = all.indexWhere((e) => e.sets.any((s) => s.id == setId));
  if (at < 0) return workout.currentExerciseId;
  return [
        ...all.skip(at),
        ...all.take(at),
      ].where((e) => !e.isDone).firstOrNull?.id ??
      workout.currentExerciseId;
}

/// The exercise to go on with: that of the break (see [exerciseOfRest]), else
/// that of the running cardio clock [clockExerciseId], else that of
/// [lastSetId], the set logged last, while it has open sets, else the
/// unfinished one that follows. Without that set it is the first unfinished
/// one. Null before the first logged set and when all is done.
String? nextExerciseId(
  RunningWorkout workout, {
  required String? lastSetId,
  required bool resting,
  required String? clockExerciseId,
}) {
  final all = workout.exercises;
  if (!all.any((e) => e.sets.any((s) => s.logged != null))) return null;
  final open = all.where((e) => !e.isDone);
  if (open.isEmpty) return null;
  if (!resting && open.any((e) => e.id == clockExerciseId)) {
    return clockExerciseId;
  }
  final known = all.any((e) => e.sets.any((s) => s.id == lastSetId));
  return known ? exerciseOfRest(workout, lastSetId) : open.first.id;
}

/// The exercise that the bar, Home and the live card name: during a break the
/// one that has it, else the current one.
String? exerciseUp(
  RunningWorkout workout, {
  required bool resting,
  required String? restSetId,
}) => resting ? exerciseOfRest(workout, restSetId) : workout.currentExerciseId;

/// Counts from absolute times, so it stays right when the app was suspended.
class RestTimer {
  const RestTimer({required this.startedAt, required this.endsAt});
  final DateTime startedAt;
  final DateTime endsAt;
}

class CardioClock {
  const CardioClock({
    required this.exerciseId,
    required this.elapsed,
    this.runningSince,
  });
  final String exerciseId;

  /// Time collected before [runningSince].
  final Duration elapsed;

  /// Null while paused.
  final DateTime? runningSince;

  /// This clock stopped at [now]. A paused one stays as it is.
  CardioClock pausedAt(DateTime now) {
    final since = runningSince;
    if (since == null) return this;
    final ran = now.difference(since);
    return CardioClock(
      exerciseId: exerciseId,
      // The clock of the device can move back.
      elapsed: elapsed + (ran.isNegative ? Duration.zero : ran),
    );
  }
}

class FinishDetails {
  const FinishDetails({
    required this.minutes,
    this.mood,
    this.note = '',
    this.bodyWeightKg,
  });

  /// The workout ends at its start plus these minutes.
  final int minutes;

  /// 1 (Bad) to 5 (Great).
  final int? mood;
  final String note;
  final double? bodyWeightKg;
}
