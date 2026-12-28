import '../domain/exercise.dart';
import '../domain/muscle.dart';
import '../models/exercise.dart';
import '../models/muscle_group.dart';
import '../services/exercise_service.dart';
import 'exercise_mapping.dart';

// From the form of an own exercise to what is stored. The form only knows the
// shown muscles and equipment, so an unchanged choice keeps the stored one,
// which can be finer.

const _groupOf = {
  Muscle.chest: MuscleGroup.chest,
  Muscle.back: MuscleGroup.back,
  Muscle.shoulders: MuscleGroup.shoulders,
  Muscle.biceps: MuscleGroup.biceps,
  Muscle.triceps: MuscleGroup.triceps,
  Muscle.forearms: MuscleGroup.forearms,
  Muscle.core: MuscleGroup.core,
  Muscle.quads: MuscleGroup.quads,
  Muscle.hamstrings: MuscleGroup.hamstrings,
  Muscle.glutes: MuscleGroup.glutes,
  Muscle.calves: MuscleGroup.calves,
};

const _equipmentNames = {
  Equipment.barbell: 'Barbell',
  Equipment.dumbbell: 'Dumbbell',
  Equipment.machine: 'Machine',
  Equipment.cable: 'Cable',
  Equipment.bodyweight: 'None',
};

typedef _Fields = ({
  String primary,
  List<String> secondary,
  List<String> instructions,
  String equipment,
  bool isBodyWeight,
  ExerciseType type,
});

_Fields _fieldsOf(OwnExerciseDraft draft, Exercise? original) {
  final cardio = draft.kind == ExerciseKind.cardio;
  final before = original == null ? null : exerciseInfoOf(original);
  final sameMain =
      before != null && before.kind == draft.kind && before.main == draft.main;
  final sameHelpers =
      sameMain &&
      before.helpers.toSet().containsAll(draft.helpers) &&
      draft.helpers.toSet().containsAll(before.helpers);
  final sameEquipment = before != null && before.equipment == draft.equipment;
  final primary = cardio
      ? MuscleGroup.cardio
      : _groupOf[draft.main] ?? MuscleGroup.na;
  return (
    primary: (sameMain ? original!.primaryMuscleGroup : primary).name,
    secondary: [
      if (sameHelpers)
        for (final group in original!.secondaryMuscleGroups) group.name
      else if (!cardio)
        for (final muscle in draft.helpers) _groupOf[muscle]!.name,
    ],
    // As one text, so that empty lines in the note stay.
    instructions: before != null && before.note == draft.note
        ? original!.instructions
        : [draft.note],
    equipment: sameEquipment
        ? original!.equipment
        : _equipmentNames[draft.equipment ?? Equipment.bodyweight]!,
    isBodyWeight: sameEquipment
        ? original!.isBodyWeightExercise
        : (draft.equipment ?? Equipment.bodyweight) == Equipment.bodyweight,
    type: cardio ? ExerciseType.cardio : ExerciseType.strength,
  );
}

// policy: allow-public-api used by the exercise store.
Future<Exercise> createFromDraft(
  ExerciseService service,
  OwnExerciseDraft draft, {
  String image = '',
}) {
  final fields = _fieldsOf(draft, null);
  return service.createCustomExercise(
    name: draft.name,
    primaryMuscleGroup: fields.primary,
    secondaryMuscleGroups: fields.secondary,
    instructions: fields.instructions,
    equipment: fields.equipment,
    image: image,
    isBodyWeightExercise: fields.isBodyWeight,
    type: fields.type,
    logsLevel: draft.logsLevel,
  );
}

// policy: allow-public-api used by the exercise store.
Future<void> updateFromDraft(
  ExerciseService service,
  Exercise original,
  OwnExerciseDraft draft, {
  required String image,
}) async {
  final fields = _fieldsOf(draft, original);
  await service.updateCustomExercise(
    original: original,
    name: draft.name,
    primaryMuscleGroup: fields.primary,
    secondaryMuscleGroups: fields.secondary,
    instructions: fields.instructions,
    equipment: fields.equipment,
    image: image,
    isBodyWeightExercise: fields.isBodyWeight,
    type: fields.type,
    logsLevel: draft.logsLevel,
  );
}
