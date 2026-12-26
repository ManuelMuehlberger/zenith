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
  });
  final String id;

  /// Prefilled values. If all sets of the exercise were planned with the same
  /// weight, the open sets take over a logged one. Reps are never taken over.
  final SetEntry planned;
  final SetEntry? logged;

  /// The set of the same kind and number the last time this exercise was done.
  final SetEntry? last;

  /// Planned and logged values are of one set, so they are of one kind.
  SetKind get kind => planned.kind;
}

class SessionExercise {
  const SessionExercise({
    required this.id,
    required this.exercise,
    required this.sets,
    required this.restSeconds,
    this.takesOverWeight = false,
  });
  final String id;
  final ExerciseInfo exercise;
  final List<SessionSet> sets;
  final int restSeconds;

  /// Whether every set was planned with the same weight, so that the open ones
  /// take over a logged one.
  final bool takesOverWeight;

  bool get isDone => sets.every((set) => set.logged != null);

  List<SetKind> get kinds => [for (final set in sets) set.kind];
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
  if (planned.kg > 0) return planned;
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
}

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
