import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/models/workout.dart';
import 'package:zenith/models/workout_exercise.dart';
import 'package:zenith/services/dao/workout_dao.dart';
import 'package:zenith/services/dao/workout_exercise_dao.dart';

import '../../helpers/test_database.dart';

void main() {
  useTestDatabase();

  final dao = WorkoutExerciseDao();

  test('stores every column, for a workout or a template', () async {
    WorkoutExercise exercise({String? workoutId, String? templateId}) =>
        WorkoutExercise(
          workoutId: workoutId,
          workoutTemplateId: templateId,
          exerciseSlug: 'squat',
          notes: 'Deep',
          orderIndex: 1,
        );

    await expectStoresEveryColumn(
      dao,
      exercise(workoutId: 'a'),
      unset: {'workoutTemplateId'},
    );
    await expectStoresEveryColumn(
      dao,
      exercise(templateId: 'a'),
      unset: {'workoutId'},
    );
  });

  test('loads exercises with their sets, both in order', () async {
    final first = exerciseWith([done(1, 10), done(2, 20)], templateId: 'a');
    final second = exerciseWith([], templateId: 'a', slug: 'squat');
    await dao.replaceForTemplate('a', [
      second.copyWith(orderIndex: 1),
      first.copyWith(orderIndex: 0, sets: first.sets.reversed.toList()),
    ]);

    final [loadedFirst, loadedSecond] = await dao.getWithSetsByTemplateId('a');

    expect(loadedFirst.id, first.id);
    expect(loadedFirst.sets.map((set) => set.actualReps), [1, 2]);
    expect(loadedSecond.sets, isEmpty);
    expect(await dao.getWithSetsByWorkoutIds(['a']), isEmpty);
  });

  test('counts how often an exercise was done in finished workouts', () async {
    Future<void> store(String id, List<String> slugs, WorkoutStatus status) =>
        WorkoutDao().saveWithExercises(
          completedWorkout(
            DateTime(2026, 6, 1),
            id: id,
            exercises: [
              for (final slug in slugs)
                exerciseWith([], workoutId: id, slug: slug),
            ],
          ).copyWith(status: status),
        );
    await store('a', ['squat', 'deadlift'], WorkoutStatus.completed);
    await store('b', ['squat'], WorkoutStatus.completed);
    await store('c', ['squat'], WorkoutStatus.inProgress);
    await dao.replaceForTemplate('template', [
      exerciseWith([], templateId: 'template', slug: 'squat'),
    ]);

    expect(await dao.getExerciseFrequency(), {'squat': 2, 'deadlift': 1});
  });

  test('changes the sets of an exercise, and removes an empty one', () async {
    final exercise = exerciseWith([done(5, 100), done(6, 100)], workoutId: 'a');
    await WorkoutDao().saveWithExercises(
      completedWorkout(DateTime(2026, 6, 1), id: 'a', exercises: [exercise]),
    );

    await dao.changeSets('a', exercise.id, (sets) => [sets.last]);
    expect(await countRows('WorkoutSet', 'setIndex = 0'), 1);
    expect(await countRows('WorkoutSet'), 1);

    await dao.changeSets('a', exercise.id, (sets) => []);
    expect(await countRows('WorkoutExercise'), 0);
  });

  test('loads the exercises of several templates', () async {
    for (final id in ['a', 'b']) {
      await dao.replaceForTemplate(id, [
        exerciseWith([goal(5, 100)], templateId: id),
      ]);
    }

    final loaded = await dao.getWithSetsByTemplateIds(['a', 'b']);

    expect(loaded.map((e) => e.sets.length), [1, 1]);
  });
}
