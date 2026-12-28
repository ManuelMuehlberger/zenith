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
  return ExerciseInfo(
    id: exercise.slug,
    name: exercise.name,
    kind: cardio ? ExerciseKind.cardio : ExerciseKind.strength,
    equipment: equipmentOf(exercise.equipment),
    main: main,
    helpers: helpersOf(main, exercise.secondaryMuscleGroups),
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
