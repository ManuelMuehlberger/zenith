import 'muscle.dart';

enum ExerciseKind { strength, cardio }

enum Equipment { barbell, dumbbell, machine, cable, bodyweight }

class ExerciseInfo {
  const ExerciseInfo({
    required this.id,
    required this.name,
    required this.kind,
    required this.equipment,
    this.main,
    this.helpers = const [],
    this.steps = const [],
    this.note = '',
    this.imagePath,
    this.isOwn = false,
    this.logsLevel = true,
    this.loadsPlates = false,
  });

  /// The exercise slug of the database.
  final String id;
  final String name;
  final ExerciseKind kind;
  final Equipment equipment;

  /// Null for cardio and for exercises without a known muscle.
  final Muscle? main;
  final List<Muscle> helpers;
  final List<String> steps;
  final String note;
  final String? imagePath;
  final bool isOwn;

  /// Whether cardio is logged with a level next to the time.
  final bool logsLevel;

  /// Whether a machine is loaded with plates. Only used for
  /// [Equipment.machine].
  final bool loadsPlates;
}

/// The two of [ranked] that come closest to [exercise], to swap it for. Both
/// train its main muscle. The same kind of movement, told by whether the
/// helpers match, counts before the same equipment. Else the order of [ranked],
/// most used first, decides. [without] are ids that are not offered.
List<ExerciseInfo> closestAlternatives(
  ExerciseInfo exercise,
  Iterable<ExerciseInfo> ranked, {
  Set<String> without = const {},
}) {
  if (exercise.main == null) return const [];
  final helpers = exercise.helpers;
  int closeness(ExerciseInfo other) {
    final movement = helpers.isEmpty
        ? other.helpers.isEmpty
        : other.helpers.any(helpers.contains);
    return (movement ? 2 : 0) + (other.equipment == exercise.equipment ? 1 : 0);
  }

  final same = [
    for (final other in ranked)
      if (other.main == exercise.main &&
          other.id != exercise.id &&
          !without.contains(other.id))
        other,
  ];
  return List.unmodifiable(
    [
      for (var score = 3; score >= 0; score--)
        ...same.where((other) => closeness(other) == score),
    ].take(2),
  );
}

class OwnExerciseDraft {
  const OwnExerciseDraft({
    this.name = '',
    this.kind = ExerciseKind.strength,
    this.main,
    this.helpers = const [],
    this.equipment,
    this.note = '',
    this.imagePath,
    this.logsLevel = true,
  });
  final String name;
  final ExerciseKind kind;
  final Muscle? main;
  final List<Muscle> helpers;
  final Equipment? equipment;
  final String note;
  final String? imagePath;
  final bool logsLevel;
}
