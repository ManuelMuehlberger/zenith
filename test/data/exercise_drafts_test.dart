import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/data/exercise_drafts.dart';
import 'package:zenith/data/exercise_mapping.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/models/exercise.dart';
import 'package:zenith/models/muscle_group.dart';
import 'package:zenith/services/dao/exercise_dao.dart';
import 'package:zenith/services/exercise_service.dart';

import '../helpers/test_database.dart';

void main() {
  useTestDatabase();

  Future<Exercise> stored(String slug) async =>
      (await ExerciseDao().getExerciseBySlug(slug))!;

  test('an unchanged choice keeps the finer stored value', () async {
    final service = ExerciseService.instance;
    await service.reload();
    final original = await service.createCustomExercise(
      name: 'Swing',
      primaryMuscleGroup: 'Lats',
      secondaryMuscleGroups: ['Trapezius', 'Forearms'],
      instructions: ['One', 'Two'],
      equipment: 'Kettlebell',
      image: '',
      isBodyWeightExercise: false,
    );

    await updateFromDraft(
      service,
      original,
      const OwnExerciseDraft(
        name: 'Swing 2',
        main: Muscle.back,
        helpers: [Muscle.forearms],
        equipment: Equipment.dumbbell,
        note: 'One\nTwo',
      ),
      image: 'swing.png',
    );

    final updated = await stored(original.slug);
    expect(updated.name, 'Swing 2');
    expect(updated.primaryMuscleGroup, MuscleGroup.lats);
    expect(updated.secondaryMuscleGroups, [
      MuscleGroup.trapezius,
      MuscleGroup.forearms,
    ]);
    expect(updated.equipment, 'Kettlebell');
    expect(updated.instructions, ['One', 'Two']);
    expect(updated.image, 'swing.png');
  });

  test('whether a level is logged is stored', () async {
    final service = ExerciseService.instance;
    await service.reload();
    final created = await createFromDraft(
      service,
      const OwnExerciseDraft(
        name: 'Walk',
        kind: ExerciseKind.cardio,
        logsLevel: false,
      ),
    );
    expect(exerciseInfoOf(await stored(created.slug)).logsLevel, isFalse);

    await updateFromDraft(
      service,
      created,
      const OwnExerciseDraft(name: 'Walk', kind: ExerciseKind.cardio),
      image: '',
    );
    expect(exerciseInfoOf(await stored(created.slug)).logsLevel, isTrue);
  });

  test('every choice of the form can be stored and read again', () async {
    final service = ExerciseService.instance;
    await service.reload();
    for (final muscle in Muscle.values) {
      final created = await createFromDraft(
        service,
        OwnExerciseDraft(name: muscle.label, main: muscle),
      );
      expect(created.primaryMuscleGroup.name, muscle.label);
      expect(created.equipment, 'None');
      expect(created.isBodyWeightExercise, isTrue);
    }
  });
}
