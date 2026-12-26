import 'cover.dart';
import 'exercise.dart';
import 'set_kind.dart';
import 'weight_way.dart';

export 'set_kind.dart'; // policy: allow-public-api sets carry it
export 'weight_way.dart'; // policy: allow-public-api exercises carry it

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
    this.way = WeightWay.last,
    this.topReps,
  });
  final String id;
  final ExerciseInfo exercise;
  final List<SetEntry> sets;
  final int restSeconds;

  /// How the weight goes on. Cardio has none of this.
  final WeightWay way;

  /// The upper number of reps of one that climbs. The planned reps of its sets
  /// are the lower one.
  final int? topReps;

  /// The upper number where it is used: the exercise climbs.
  int? get range => way == WeightWay.climbs ? topReps : null;

  PlannedExercise copyWith({
    String? id,
    ExerciseInfo? exercise,
    List<SetEntry>? sets,
    int? restSeconds,
    WeightWay? way,
    int? topReps,
  }) => PlannedExercise(
    id: id ?? this.id,
    exercise: exercise ?? this.exercise,
    sets: sets ?? this.sets,
    restSeconds: restSeconds ?? this.restSeconds,
    way: way ?? this.way,
    topReps: topReps ?? this.topReps,
  );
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
