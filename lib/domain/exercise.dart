import 'muscle.dart';

enum ExerciseKind { strength, cardio }

enum Equipment { barbell, dumbbell, machine, cable, bodyweight }

/// On these machines the weight is help: more of it makes the exercise easier.
const _helpedIds = {'assisted-dip', 'assisted-pull-up', 'assisted-chin-up'};

/// These move the whole body, and the weight comes on top of it.
const _wholeBodyIds = {
  'pull-up',
  'pull-up-with-a-neutral-grip',
  'ring-pull-up',
  'towel-pull-up',
  'chest-to-bar',
  'chin-up',
  'bar-dip',
  'ring-dip',
};

class ExerciseInfo {
  const ExerciseInfo({
    required this.id,
    required this.name,
    required this.kind,
    required this.equipment,
    this.main,
    this.helpers = const [],
    this.parts = const {},
    this.alsoWorks = const [],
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

  /// The part worked most of the main muscle and of the helping ones, for those
  /// that are split. Empty for own exercises.
  final Map<Muscle, MusclePart> parts;

  /// Other parts of the main muscle that work hard too.
  final List<MusclePart> alsoWorks;

  /// The part of the main muscle.
  MusclePart? get part => parts[main];
  final List<String> steps;
  final String note;
  final String? imagePath;
  final bool isOwn;

  /// Whether cardio is logged with a level next to the time.
  final bool logsLevel;

  /// Whether a machine is loaded with plates. Only used for
  /// [Equipment.machine].
  final bool loadsPlates;

  /// Whether the weight takes some of the body weight off, as on the machine
  /// for assisted pull-ups. More of it is no progress.
  bool get weightHelps => _helpedIds.contains(id);

  /// Whether the body weight is part of what is lifted: pull-ups, chin-ups and
  /// dips.
  bool get liftsBody => weightHelps || _wholeBodyIds.contains(id);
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
