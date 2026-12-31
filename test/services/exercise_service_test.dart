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
    test('are put back as they were', () async {
      final before = await create('Carry');
      await rename(before, 'Walk');

      await service.putBackCustomExercise(before);

      final now = service.allExercises.firstWhere((e) => e.slug == before.slug);
      expect(now.name, 'Carry');
      expect(now.primaryMuscleGroup, before.primaryMuscleGroup);
    });

    test('are cleaned up, stored and listed', () async {
      final created = await create(' Wall Sit ');

      expect(created.slug, matches(r'^custom-wall-sit-[0-9a-f]{12}$'));
      expect(created.name, 'Wall Sit');
      expect(created.primaryMuscleGroup, MuscleGroup.quads);
      expect(created.secondaryMuscleGroups, [MuscleGroup.glutes]);
      expect(created.instructions, ['Lean against a wall']);
      expect(created.equipment, 'None');
      expect((created.isBodyWeightExercise, created.isCustom), (true, true));
      expect(service.exercises, contains(created));

      await service.loadExercises();
      expect(bundled(created.slug).instructions, created.instructions);
    });

    test('with the same or an unusable name get their own slug', () async {
      final slugs = [
        for (final name in ['Wall Sit', 'Wall sit!', '???', '深蹲'])
          (await create(name)).slug,
      ];
      for (final (index, name) in [
        'wall-sit',
        'wall-sit',
        'exercise',
        'exercise',
      ].indexed) {
        expect(slugs[index], matches('^custom-$name-[0-9a-f]{12}\$'));
      }
      expect(slugs.toSet(), hasLength(4));
      await expectLater(create(' '), throwsArgumentError);
    });

    test('made before slugs had a random end keep the one they have', () async {
      final made = await create('Wall Sit');
      final old = Exercise.fromMap({
        ...made.toMap(),
        'slug': 'custom-wall-sit',
      });
      await ExerciseDao().createCustomExercise(old);
      await service.loadExercises();
      expect((await rename(bundled(old.slug), 'Press')).slug, old.slug);
      expect((await create('Wall Sit')).slug, isNot(old.slug));
      expect(bundled(old.slug).name, 'Press');
    });

    test('can be edited, but keep their slug', () async {
      final created = await create('Wall Sit');
      final updated = await rename(created, ' Press ');

      expect((updated.slug, updated.name), (created.slug, 'Press'));
      await service.loadExercises();
      expect(bundled(created.slug).name, 'Press');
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

  test('a deleted custom exercise can be restored', () async {
    final created = await create('Wall Sit');
    final undo = await service.deleteCustomExercise(created);
    await undo();
    expect(service.exercises.map((e) => e.slug), contains(created.slug));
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

  test('the plates of a machine stay when it is edited', () async {
    final own = await service.createCustomExercise(
      name: 'My press',
      primaryMuscleGroup: 'quads',
      secondaryMuscleGroups: const [],
      instructions: const [],
      equipment: 'Machine',
      image: '',
      isBodyWeightExercise: false,
    );
    expect(own.loadsPlates, isFalse);
    await service.setLoadsPlates(own.slug, true);
    final switched = service.exercises.singleWhere((e) => e.slug == own.slug);
    expect(switched.loadsPlates, isTrue);

    final updated = await service.updateCustomExercise(
      original: switched,
      name: 'My sled',
      primaryMuscleGroup: 'quads',
      secondaryMuscleGroups: const [],
      instructions: const [],
      equipment: 'Machine',
      image: '',
      isBodyWeightExercise: false,
      type: ExerciseType.strength,
    );

    expect(updated.loadsPlates, isTrue);
    expect(
      (await ExerciseDao().getExerciseBySlug(own.slug))!.loadsPlates,
      isTrue,
    );
  });
}
