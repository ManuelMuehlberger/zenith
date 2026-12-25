import 'cover.dart';
import 'exercise.dart';
import 'set_kind.dart';

export 'set_kind.dart'; // policy: allow-public-api sets carry it

/// One set, planned or logged. Weights are kilograms everywhere.
class SetEntry {
  const SetEntry({
    this.reps = 0,
    this.kg = 0,
    this.seconds = 0,
    this.level = 0,
    this.kind = SetKind.normal,
  });
  const SetEntry.strength({
    required this.reps,
    required this.kg,
    this.kind = SetKind.normal,
  }) : seconds = 0,
       level = 0;
  const SetEntry.cardio({required this.seconds, required this.level})
    : reps = 0,
      kg = 0,
      kind = SetKind.normal;
  final SetKind kind;
  final int reps;
  final double kg;
  final int seconds;

  /// Cardio effort, 1 to 10. 0 when not set.
  final int level;

  SetEntry copyWith({int? reps, double? kg, SetKind? kind}) => SetEntry(
    reps: reps ?? this.reps,
    kg: kg ?? this.kg,
    seconds: seconds,
    level: level,
    kind: kind ?? this.kind,
  );
}

class PlannedExercise {
  const PlannedExercise({
    required this.id,
    required this.exercise,
    required this.sets,
    required this.restSeconds,
  });
  final String id;
  final ExerciseInfo exercise;
  final List<SetEntry> sets;
  final int restSeconds;
}

/// A workout the user can start. Stored as WorkoutTemplate.
class WorkoutPlan {
  const WorkoutPlan({
    required this.id,
    required this.name,
    required this.style,
    required this.color,
    this.exercises = const [],
    this.folderId,
    this.lastDone,
    this.coverImage,
  });
  final String id;
  final String name;
  final CoverStyle style;
  final CoverColor color;

  /// The name of the own picture used as cover, else [style] is drawn.
  final String? coverImage;
  final List<PlannedExercise> exercises;
  final String? folderId;
  final DateTime? lastDone;
}

/// Folders hold workouts only, never other folders.
class PlanFolder {
  const PlanFolder({required this.id, required this.name});
  final String id;
  final String name;
}

enum StarterPlan { pushPullLegs, fullBody, upperLower }
