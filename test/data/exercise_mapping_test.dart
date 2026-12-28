import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/data/exercise_mapping.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/models/exercise.dart';
import 'package:zenith/models/muscle_group.dart';
import 'package:zenith/services/dao/exercise_dao.dart';

import '../helpers/test_database.dart';

void main() {
  useTestDatabase();

  test('every stored muscle group is shown as in the design', () {
    const table = {
      Muscle.chest: 'chest',
      Muscle.back: 'back lats lowerBack trapezius',
      Muscle.shoulders:
          'shoulders frontDeltoids lateralDeltoids rearDeltoids rotatorCuff',
      Muscle.biceps: 'biceps',
      Muscle.triceps: 'triceps',
      Muscle.forearms: 'forearms forearmFlexors',
      Muscle.core: 'core abs obliques',
      Muscle.quads: 'quads adductors legs',
      Muscle.hamstrings: 'hamstrings',
      Muscle.glutes: 'glutes abductors',
      Muscle.calves: 'calves',
      null: 'cardio na',
    };
    final expected = {
      for (final MapEntry(:key, :value) in table.entries)
        for (final name in value.split(' '))
          MuscleGroup.values.byName(name): key,
    };

    expect(expected.length, MuscleGroup.values.length);
    for (final group in MuscleGroup.values) {
      expect(muscleOf(group), expected[group], reason: group.name);
    }
  });

  test('helpers of the main group are dropped and others count once', () {
    final helpers = helpersOf(Muscle.back, const [
      MuscleGroup.lats,
      MuscleGroup.biceps,
      MuscleGroup.forearms,
      MuscleGroup.cardio,
    ]);

    expect(helpers, [Muscle.biceps, Muscle.forearms]);
  });

  test('every bundled exercise can be shown', () async {
    final bundled = await ExerciseDao().getAllExercises();

    expect(bundled, hasLength(310));
    for (final exercise in bundled) {
      expect(
        equipmentByName,
        contains(exercise.equipment.toLowerCase()),
        reason: exercise.slug,
      );
      final info = exerciseInfoOf(exercise);
      final cardio = exercise.type == ExerciseType.cardio;
      expect(info.kind == ExerciseKind.cardio, cardio, reason: info.id);
      if (cardio) expect(info.main, isNull, reason: info.id);
      expect(info.helpers, isNot(contains(info.main)), reason: info.id);
      expect(info.helpers.toSet(), hasLength(info.helpers.length));
      expect((info.isOwn, info.steps), (false, exercise.instructions));
    }
  });

  test('other equipment is shown under the five kinds', () {
    expect(equipmentOf('Kettlebell'), Equipment.dumbbell);
    expect(equipmentOf('Resistance Band'), Equipment.cable);
    expect(equipmentOf('Gripper'), Equipment.bodyweight);
    expect(equipmentOf(''), Equipment.bodyweight);
  });

  test('an own exercise shows its instructions as notes', () {
    final info = exerciseInfoOf(
      pictureOf: (image) => '/pictures/$image',
      Exercise(
        slug: 'custom-wall-sit',
        name: 'Wall sit',
        primaryMuscleGroup: MuscleGroup.quads,
        secondaryMuscleGroups: const [],
        instructions: const ['Back to the wall', 'Hold'],
        image: 'wall.png',
        animation: '',
        isCustom: true,
      ),
    );

    expect(info.note, 'Back to the wall\nHold');
    expect(info.steps, isEmpty);
    expect((info.isOwn, info.imagePath), (true, '/pictures/wall.png'));
  });

  test('the plates of a machine are shown', () async {
    final press = (await ExerciseDao().getExerciseBySlug('leg-press'))!;

    expect(exerciseInfoOf(press).loadsPlates, isTrue);
  });
}
