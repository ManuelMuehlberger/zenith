import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/models/exercise.dart';
import 'package:zenith/models/muscle_group.dart';
import 'package:zenith/services/dao/exercise_dao.dart';
import 'package:zenith/services/dao/plan_dao.dart';

import '../../helpers/test_database.dart';

void main() {
  useTestDatabase();

  final dao = ExerciseDao();

  Exercise exercise({String name = 'Mine'}) => Exercise(
    slug: 'custom-mine',
    name: name,
    primaryMuscleGroup: MuscleGroup.quads,
    secondaryMuscleGroups: const [MuscleGroup.glutes, MuscleGroup.abs],
    instructions: const ['One', 'Two'],
    equipment: 'Barbell',
    image: 'image.png',
    animation: 'animation.gif',
    muscleActivation: const {MuscleGroup.quads: 0.8},
    exerciseIntensity: 1.5,
    isBodyWeightExercise: true,
    isCustom: true,
    type: ExerciseType.cardio,
    logsLevel: false,
    loadsPlates: true,
  );

  test('stores every column', () async {
    await expectStoresEveryColumn(dao, exercise(), idColumn: 'slug');
  });

  test('finds and updates by slug', () async {
    await dao.createCustomExercise(exercise());
    expect((await dao.getExerciseBySlug('custom-mine'))!.name, 'Mine');
    expect(await dao.getExerciseBySlug('missing'), isNull);

    expect(await dao.updateExercise(exercise(name: 'New')), 1);
    expect((await dao.getExerciseBySlug('custom-mine'))!.name, 'New');
  });

  test('an archived exercise can be brought back', () async {
    final dao = ExerciseDao();
    await dao.createCustomExercise(exercise());
    Future<bool> archived() async =>
        (await dao.getExerciseBySlug('custom-mine'))!.isArchived;

    await PlanDao().archiveExercise('custom-mine');
    expect(await archived(), isTrue);
    await dao.unarchiveBySlug('custom-mine');

    expect(await archived(), isFalse);
  });

  test('the plates of a machine can be switched', () async {
    await dao.createCustomExercise(exercise());

    await dao.setLoadsPlates('custom-mine', false);

    expect((await dao.getExerciseBySlug('custom-mine'))!.loadsPlates, isFalse);
    await dao.setLoadsPlates('leg-press', false);
    expect((await dao.getExerciseBySlug('leg-press'))!.loadsPlates, isFalse);
  });

  test('the switch is stored in the gym, not with the exercise', () async {
    await dao.createCustomExercise(exercise());
    final db = await dao.database;
    Future<Object?> column() async => (await db.query(
      'Exercise',
      where: "slug = 'custom-mine'",
    )).single['loadsPlates'];

    expect(
      (await db.query('GymMachine')).single['exerciseSlug'],
      'custom-mine',
    );
    expect(await column(), 0);
    final all = await dao.getAllExercises();
    expect(all.firstWhere((e) => e.slug == 'custom-mine').loadsPlates, isTrue);

    await dao.updateExercise((await dao.getExerciseBySlug('custom-mine'))!);
    expect((await dao.getExerciseBySlug('custom-mine'))!.loadsPlates, isTrue);
    expect(await column(), 0);
  });

  test('without a switch an exercise is as usual', () async {
    final read = {
      for (final exercise in await dao.getAllExercises())
        exercise.slug: exercise.loadsPlates,
    };

    expect(read['leg-press'], isTrue);
    expect(read['bench-press'], isFalse);
  });
}
