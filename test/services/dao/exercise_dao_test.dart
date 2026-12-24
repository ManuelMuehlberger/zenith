import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/models/exercise.dart';
import 'package:zenith/models/muscle_group.dart';
import 'package:zenith/services/dao/exercise_dao.dart';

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

  test('finds, updates and archives by slug', () async {
    await dao.createCustomExercise(exercise());
    expect((await dao.getExerciseBySlug('custom-mine'))!.name, 'Mine');
    expect(await dao.getExerciseBySlug('missing'), isNull);

    expect(await dao.updateExercise(exercise(name: 'New')), 1);
    expect((await dao.getExerciseBySlug('custom-mine'))!.name, 'New');

    final count = (await dao.getAllExercises()).length;
    await dao.archiveBySlug('custom-mine');
    expect((await dao.getExerciseBySlug('custom-mine'))!.isArchived, isTrue);
    expect(await dao.getAllExercises(), hasLength(count));
  });

  test('an archived exercise can be brought back', () async {
    final dao = ExerciseDao();
    Future<bool> archived() async =>
        (await dao.getExerciseBySlug('squat'))!.isArchived;

    await dao.archiveBySlug('squat');
    expect(await archived(), isTrue);
    await dao.unarchiveBySlug('squat');

    expect(await archived(), isFalse);
  });

  test('the plates of a machine can be switched', () async {
    await dao.createCustomExercise(exercise());

    await dao.setLoadsPlates('custom-mine', false);

    expect((await dao.getExerciseBySlug('custom-mine'))!.loadsPlates, isFalse);
    await dao.setLoadsPlates('leg-press', false);
    expect((await dao.getExerciseBySlug('leg-press'))!.loadsPlates, isFalse);
  });
}
