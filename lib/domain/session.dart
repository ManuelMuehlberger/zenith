import 'cover.dart';
import 'exercise.dart';
import 'plan.dart';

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

  /// The same set number the last time this exercise was done.
  final SetEntry? last;
}

class SessionExercise {
  const SessionExercise({
    required this.id,
    required this.exercise,
    required this.sets,
    required this.restSeconds,
  });
  final String id;
  final ExerciseInfo exercise;
  final List<SessionSet> sets;
  final int restSeconds;

  bool get isDone => sets.every((set) => set.logged != null);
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
