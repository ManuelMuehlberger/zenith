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
