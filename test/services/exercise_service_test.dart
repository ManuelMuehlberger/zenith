import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/models/exercise.dart';
import 'package:zenith/models/muscle_group.dart';
import 'package:zenith/services/dao/exercise_dao.dart';
import 'package:zenith/services/exercise_service.dart';

import '../helpers/test_database.dart';

void main() {
  useTestDatabase();

  late ExerciseService service;

  setUp(() async {
    service = ExerciseService.withDependencies(exerciseDao: ExerciseDao());
    await service.loadExercises();
  });

  Exercise bundled(String slug) =>
      service.exercises.singleWhere((exercise) => exercise.slug == slug);

  Future<Exercise> create(String name) => service.createCustomExercise(
    name: name,
    primaryMuscleGroup: 'Quads',
    secondaryMuscleGroups: ['Glutes', ' '],
    instructions: [' Lean against a wall ', ''],
    equipment: ' None ',
    image: '',
    isBodyWeightExercise: true,
  );

  Future<Exercise> rename(Exercise exercise, String name) =>
      service.updateCustomExercise(
        original: exercise,
        name: name,
        primaryMuscleGroup: 'Chest',
        secondaryMuscleGroups: const [],
        instructions: const [],
        equipment: 'Barbell',
        image: '',
        isBodyWeightExercise: false,
        type: ExerciseType.strength,
      );

  test('unreadable exercises leave the list empty', () async {
    expect(service.exercises, isNotEmpty);
    await dropTable('Exercise');

    await service.loadExercises();

    expect(service.exercises, isEmpty);
  });

  group('custom exercises', () {
    test('are cleaned up, stored and listed', () async {
      final created = await create(' Wall Sit ');

      expect((created.slug, created.name), ('custom-wall-sit', 'Wall Sit'));
      expect(created.primaryMuscleGroup, MuscleGroup.quads);
      expect(created.secondaryMuscleGroups, [MuscleGroup.glutes]);
      expect(created.instructions, ['Lean against a wall']);
      expect(created.equipment, 'None');
      expect((created.isBodyWeightExercise, created.isCustom), (true, true));
      expect(service.exercises, contains(created));

      await service.loadExercises();
      expect(bundled('custom-wall-sit').instructions, created.instructions);
    });

    test('with the same or an unusable name get their own slug', () async {
      expect(
        [
          for (final name in ['Wall Sit', 'Wall sit!', '???', '深蹲'])
            (await create(name)).slug,
        ],
        [
          'custom-wall-sit',
          'custom-wall-sit-2',
          'custom-exercise',
          'custom-exercise-2',
        ],
      );
      await expectLater(create(' '), throwsArgumentError);
    });

    test('can be edited, but keep their slug', () async {
      final updated = await rename(await create('Wall Sit'), ' Press ');

      expect((updated.slug, updated.name), ('custom-wall-sit', 'Press'));
      await service.loadExercises();
      expect(bundled('custom-wall-sit').name, 'Press');
      await expectLater(rename(updated, ' '), throwsArgumentError);
    });

    test('a deleted one is no longer offered but keeps its name', () async {
      final created = await create('Wall Sit');

      await service.deleteCustomExercise(created);
      await service.loadExercises();

      expect(
        service.exercises.map((e) => e.slug),
        isNot(contains(created.slug)),
      );
      expect(
        service.searchExercises('Wall Sit').map((e) => e.slug),
        isNot(contains(created.slug)),
      );
      expect(
        service.allExercises.singleWhere((e) => e.slug == created.slug).name,
        'Wall Sit',
      );
    });

    test('a new one with a deleted name starts its own history', () async {
      final first = await create('Wall Sit');
      await service.deleteCustomExercise(first);

      final second = await create('Wall Sit');

      expect(second.slug, isNot(first.slug));
    });

    test('are the only ones that can be edited or deleted', () async {
      final benchPress = bundled('bench-press');

      await expectLater(rename(benchPress, 'Mine'), throwsArgumentError);
      await expectLater(
        service.deleteCustomExercise(benchPress),
        throwsArgumentError,
      );
    });
  });

  group('search', () {
    List<Exercise> search(String query) => service.searchExercises(query);

    test('finds names, muscles and equipment in any case', () {
      expect(search('bench press').map((e) => e.slug), contains('bench-press'));
      expect(search('  BENCH press '), search('bench press'));
      expect(
        search('biceps')
            .take(5)
            .every(
              (e) =>
                  e.name.contains('Biceps') ||
                  e.primaryMuscleGroup == MuscleGroup.biceps ||
                  e.secondaryMuscleGroups.contains(MuscleGroup.biceps),
            ),
        isTrue,
      );
      expect(search('kettlebell').first.equipment, contains('Kettlebell'));
    });

    test('an empty query lists everything', () {
      expect(search('  '), service.exercises);
    });

    test('odd queries find nothing and do not fail', () {
      expect(search('zzqxzzqx'), isEmpty);
      expect(() => search('*[(\\' * 50), returnsNormally);
    });
  });

  test('a deleted custom exercise can be restored', () async {
    final created = await create('Wall Sit');
    await service.deleteCustomExercise(created);

    await service.restoreCustomExercise(created.slug);

    expect(service.exercises.map((e) => e.slug), contains(created.slug));
  });

  test('reloading throws where loading leaves the list empty', () async {
    await service.reload();
    await dropTable('Exercise');

    await expectLater(service.reload(), throwsException);

    expect(service.exercises, isNotEmpty);
  });
}
