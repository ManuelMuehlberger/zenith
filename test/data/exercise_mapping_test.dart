import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/data/exercise_mapping.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/models/exercise.dart';
import 'package:zenith/models/muscle_group.dart';
import 'package:zenith/services/dao/exercise_dao.dart';
import 'package:zenith/services/database_helper.dart';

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

  test('every bundled exercise of a split muscle has a part', () async {
    final bundled = await ExerciseDao().getAllExercises();

    for (final exercise in bundled) {
      final info = exerciseInfoOf(exercise);
      // Cardio counts for no muscle.
      if (info.kind == ExerciseKind.cardio) continue;
      for (final muscle in [?info.main, ...info.helpers]) {
        expect(
          info.parts[muscle]?.muscle,
          MusclePart.of(muscle).isEmpty ? isNull : muscle,
          reason: '${exercise.slug} ${muscle.name}',
        );
      }
    }
  });

  test('the part is the one the activation names strongest', () async {
    final bundled = {
      for (final exercise in await ExerciseDao().getAllExercises())
        exercise.slug: exerciseInfoOf(exercise),
    };
    MusclePart? part(String slug) => bundled[slug]!.part;

    expect(part('pull-up'), MusclePart.lats);
    expect(part('seated-machine-row'), MusclePart.middleBack);
    expect(part('dumbbell-shrug'), MusclePart.traps);
    expect(part('floor-back-extension'), MusclePart.lowerBack);
    // The data counts the whole back above the lats here.
    expect(part('chin-up'), MusclePart.lats);
    expect(part('chest-to-bar'), MusclePart.lats);
    expect(part('towel-pull-up'), MusclePart.lats);
    // It has no upper chest, and only the raised feet reach it.
    expect(part('incline-bench-press'), MusclePart.upperChest);
    expect(part('decline-push-up'), MusclePart.upperChest);
    expect(part('incline-push-up'), MusclePart.chest);
    expect(part('bench-press'), MusclePart.chest);
    // "Shoulders" and the rotator cuffs name no part.
    expect(part('seated-dumbbell-shoulder-press'), MusclePart.frontShoulders);
    expect(part('split-jerk'), MusclePart.frontShoulders);
    expect(part('cuban-press'), MusclePart.sideShoulders);
    expect(part('face-pull'), MusclePart.rearShoulders);
    expect(part('high-to-low-wood-chop-with-cable'), MusclePart.obliques);
    // The helping muscles have theirs.
    expect(
      bundled['incline-dumbbell-press']!.parts[Muscle.shoulders],
      MusclePart.frontShoulders,
    );
    // A pull takes the rear of the shoulders along, a dip the front.
    for (final slug in ['pull-up', 'barbell-row']) {
      expect(
        bundled[slug]!.parts[Muscle.shoulders],
        MusclePart.rearShoulders,
        reason: slug,
      );
    }
    expect(
      bundled['bar-dip']!.parts[Muscle.shoulders],
      MusclePart.frontShoulders,
    );
    expect(bundled['pull-up']!.alsoWorks, [MusclePart.middleBack]);
    expect(bundled['dumbbell-shrug']!.alsoWorks, isEmpty);
    expect(bundled['incline-bench-press']!.alsoWorks, isEmpty);
  });

  test('own exercises and cardio have no part', () {
    Exercise made({bool own = false, ExerciseType? type}) => Exercise(
      slug: 'x',
      name: 'X',
      primaryMuscleGroup: MuscleGroup.back,
      secondaryMuscleGroups: const [MuscleGroup.abs],
      instructions: const [],
      image: '',
      animation: '',
      muscleActivation: const {MuscleGroup.lats: 1},
      isCustom: own,
      type: type ?? ExerciseType.strength,
    );

    expect(exerciseInfoOf(made()).parts, {
      Muscle.back: MusclePart.lats,
      Muscle.core: MusclePart.abs,
    });
    expect(exerciseInfoOf(made(own: true)).parts, isEmpty);
    expect(exerciseInfoOf(made(type: ExerciseType.cardio)).parts, isEmpty);
  });

  test(
    'an install from before the sync of today gets the activation',
    () async {
      var db = await DatabaseHelper().database;
      await db.update('Exercise', {'muscleActivation': null});
      await db.execute('PRAGMA user_version = 27');
      await DatabaseHelper().close();
      db = await DatabaseHelper().database;

      final pullUp = (await ExerciseDao().getAllExercises()).firstWhere(
        (exercise) => exercise.slug == 'pull-up',
      );
      expect(
        (await db.rawQuery('PRAGMA user_version')).single['user_version'],
        DatabaseHelper.schemaVersion,
      );
      expect(exerciseInfoOf(pullUp).part, MusclePart.lats);
    },
  );
}
