import '../domain/exercise.dart';
import '../domain/muscle.dart';
import '../models/exercise.dart';
import '../models/muscle_group.dart';

/// The shown group of each stored one (DESIGN 7.1). Cardio has none.
// policy: allow-public-api shared by all stores that show exercises.
Muscle? muscleOf(MuscleGroup group) => switch (group) {
  MuscleGroup.chest => Muscle.chest,
  MuscleGroup.back ||
  MuscleGroup.lats ||
  MuscleGroup.lowerBack ||
  MuscleGroup.trapezius => Muscle.back,
  MuscleGroup.shoulders ||
  MuscleGroup.frontDeltoids ||
  MuscleGroup.lateralDeltoids ||
  MuscleGroup.rearDeltoids ||
  MuscleGroup.rotatorCuff => Muscle.shoulders,
  MuscleGroup.biceps => Muscle.biceps,
  MuscleGroup.triceps => Muscle.triceps,
  MuscleGroup.forearms || MuscleGroup.forearmFlexors => Muscle.forearms,
  MuscleGroup.core || MuscleGroup.abs || MuscleGroup.obliques => Muscle.core,
  MuscleGroup.quads ||
  MuscleGroup.adductors ||
  MuscleGroup.legs => Muscle.quads,
  MuscleGroup.hamstrings => Muscle.hamstrings,
  MuscleGroup.glutes || MuscleGroup.abductors => Muscle.glutes,
  MuscleGroup.calves => Muscle.calves,
  MuscleGroup.cardio || MuscleGroup.na => null,
};

/// MU1: helpers in the group of the main muscle are dropped, and several in one
/// group count once.
// policy: allow-public-api the MU1 rule, shared by all stores.
List<Muscle> helpersOf(Muscle? main, Iterable<MuscleGroup> groups) =>
    List.unmodifiable({
      for (final group in groups)
        if (muscleOf(group) case final Muscle muscle when muscle != main)
          muscle,
    });

/// The part a stored activation name speaks of. "Shoulders", "Rotator Cuffs"
/// and "Core" name no part.
const Map<MuscleGroup, MusclePart> _partByName = {
  MuscleGroup.chest: MusclePart.chest,
  MuscleGroup.lats: MusclePart.lats,
  MuscleGroup.back: MusclePart.middleBack,
  MuscleGroup.lowerBack: MusclePart.lowerBack,
  MuscleGroup.trapezius: MusclePart.traps,
  MuscleGroup.frontDeltoids: MusclePart.frontShoulders,
  MuscleGroup.lateralDeltoids: MusclePart.sideShoulders,
  MuscleGroup.rearDeltoids: MusclePart.rearShoulders,
  MuscleGroup.abs: MusclePart.abs,
  MuscleGroup.obliques: MusclePart.obliques,
};

/// Where no name of the activation points to a part.
const Map<Muscle, MusclePart> _usualPart = {
  Muscle.chest: MusclePart.chest,
  Muscle.back: MusclePart.middleBack,
  Muscle.shoulders: MusclePart.frontShoulders,
  Muscle.core: MusclePart.abs,
};

/// Bundled exercises whose activation does not tell the part. The pull-ups
/// count the whole back above the lats, and the data has no upper chest at
/// all: inclined presses, push-ups with raised feet and the reverse grip work
/// it most.
const Map<String, MusclePart> _partOfExercise = {
  'chin-up': MusclePart.lats,
  'chest-to-bar': MusclePart.lats,
  'towel-pull-up': MusclePart.lats,
  'incline-bench-press': MusclePart.upperChest,
  'incline-dumbbell-press': MusclePart.upperChest,
  'smith-machine-incline-bench-press': MusclePart.upperChest,
  'decline-push-up': MusclePart.upperChest,
  'smith-machine-reverse-grip-bench-press': MusclePart.upperChest,
};

/// An activation from which a part works hard too.
const _worksToo = 0.5;

/// The part of [muscle] that [exercise] works most, null where the muscle is
/// not split. A pull for the back takes the rear of the shoulders along where
/// the data only says shoulders.
MusclePart? _partOf(Exercise exercise, Muscle muscle, {Muscle? main}) {
  final known = _partOfExercise[exercise.slug];
  if (known?.muscle == muscle) return known;
  var best = main == Muscle.back && muscle == Muscle.shoulders
      ? MusclePart.rearShoulders
      : _usualPart[muscle];
  var most = 0.0;
  for (final MapEntry(key: name, value: part) in _partByName.entries) {
    final activation = exercise.muscleActivation[name] ?? 0;
    if (part.muscle == muscle && activation > most) {
      best = part;
      most = activation;
    }
  }
  return best;
}

/// The parts of [muscles]. Own exercises have none.
Map<Muscle, MusclePart> _partsOf(
  Exercise exercise, {
  required Muscle? main,
  required Iterable<Muscle> helpers,
}) {
  if (exercise.isCustom || exercise.muscleActivation.isEmpty) return const {};
  return Map.unmodifiable({
    for (final muscle in [?main, ...helpers])
      muscle: ?_partOf(exercise, muscle, main: main),
  });
}

/// The other parts of the muscle of [main] that work hard too. The chest has
/// one name only, which says nothing about its other part.
List<MusclePart> _alsoWorked(Exercise exercise, MusclePart? main) {
  if (main == null || main.muscle == Muscle.chest) return const [];
  return List.unmodifiable([
    for (final MapEntry(key: name, value: part) in _partByName.entries)
      if (part != main &&
          part.muscle == main.muscle &&
          (exercise.muscleActivation[name] ?? 0) >= _worksToo)
        part,
  ]);
}

/// The stored equipment names and what they are shown as (MU2), in lower case.
const Map<String, Equipment> equipmentByName = {
  'barbell': Equipment.barbell,
  'dumbbell': Equipment.dumbbell,
  'kettlebell': Equipment.dumbbell,
  'plate': Equipment.dumbbell,
  'machine': Equipment.machine,
  'cable': Equipment.cable,
  'resistance band': Equipment.cable,
  'band': Equipment.cable,
  'bodyweight': Equipment.bodyweight,
  'none': Equipment.bodyweight,
  'medicine ball': Equipment.bodyweight,
  'gymnastics rings': Equipment.bodyweight,
  'gripper': Equipment.bodyweight,
};

/// Unknown and empty names count as bodyweight.
// policy: allow-public-api the MU2 rule, shared by all stores.
Equipment equipmentOf(String name) =>
    equipmentByName[name.trim().toLowerCase()] ?? Equipment.bodyweight;

/// Own exercises keep their notes where bundled ones keep their steps.
// policy: allow-public-api shared by all stores that show exercises.
ExerciseInfo exerciseInfoOf(
  Exercise exercise, {
  String? Function(String image)? pictureOf,
}) {
  final cardio = exercise.type == ExerciseType.cardio;
  final main = cardio ? null : muscleOf(exercise.primaryMuscleGroup);
  final helpers = helpersOf(main, exercise.secondaryMuscleGroups);
  final parts = cardio
      ? const <Muscle, MusclePart>{}
      : _partsOf(exercise, main: main, helpers: helpers);
  return ExerciseInfo(
    id: exercise.slug,
    name: exercise.name,
    kind: cardio ? ExerciseKind.cardio : ExerciseKind.strength,
    equipment: equipmentOf(exercise.equipment),
    main: main,
    helpers: helpers,
    parts: parts,
    alsoWorks: _alsoWorked(exercise, parts[main]),
    steps: exercise.isCustom ? const [] : exercise.instructions,
    note: exercise.isCustom ? exercise.instructions.join('\n') : '',
    imagePath: exercise.image.isEmpty
        ? null
        : (pictureOf == null ? exercise.image : pictureOf(exercise.image)),
    isOwn: exercise.isCustom,
    logsLevel: exercise.logsLevel,
    loadsPlates: exercise.loadsPlates,
  );
}
