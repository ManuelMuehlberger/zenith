import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/models/workout.dart';
import 'package:zenith/services/dao/workout_dao.dart';
import 'package:zenith/services/dao/workout_exercise_dao.dart';

import '../../helpers/test_database.dart';

void main() {
  useTestDatabase();

  final dao = WorkoutDao();
  final exercises = WorkoutExerciseDao();

  test('stores every column', () async {
    await expectStoresEveryColumn(
      dao,
      Workout(
        name: 'Push',
        description: 'Chest',
        folderId: 'folder',
        notes: 'Good',
        lastUsed: '2026-06-01',
        orderIndex: 3,
        status: WorkoutStatus.completed,
        templateId: 'template',
        startedAt: DateTime(2026, 6, 1, 12),
        completedAt: DateTime(2026, 6, 1, 13),
        mood: 4,
        coverStyle: 'rings',
        coverColor: 'night',
        coverImage: 'cover_a.jpg',
      ),
    );
  });

  test('finds workouts by status', () async {
    for (final status in WorkoutStatus.values) {
      await dao.insert(Workout(name: status.name, status: status));
    }

    expect((await dao.getInProgressWorkouts()).single.name, 'inProgress');
    expect(
      (await dao.getWorkoutsByStatus(WorkoutStatus.completed)).single.name,
      'completed',
    );
    expect(await dao.getAllWorkouts(), hasLength(WorkoutStatus.values.length));
  });

  test('saving replaces the exercises and sets of that workout', () async {
    final workout = completedWorkout(
      DateTime(2026, 6, 1),
      id: 'a',
      exercises: [
        exerciseWith([done(5, 100), done(5, 110)], workoutId: 'a'),
        exerciseWith([done(5, 60)], workoutId: 'a', slug: 'squat'),
      ],
    );
    await dao.saveWithExercises(workout);
    await dao.saveWithExercises(
      completedWorkout(
        DateTime(2026, 6, 2),
        id: 'b',
        exercises: [
          exerciseWith([done(1, 1)], workoutId: 'b'),
        ],
      ),
    );

    await dao.saveWithExercises(
      workout.copyWith(name: 'New', exercises: [workout.exercises.last]),
    );

    expect((await dao.getWorkoutById('a'))!.name, 'New');
    final stored = await exercises.getWithSetsByWorkoutIds(['a']);
    expect(stored.single.exerciseSlug, 'squat');
    expect(stored.single.sets.single.actualWeight, 60);
    expect(await countRows('WorkoutSet'), 2);
  });

  test('mood and note are written alone, an empty note as none', () async {
    await dao.insert(Workout(id: 'a', name: 'A', notes: 'Old'));

    await dao.saveMood('a', mood: 2, note: '');

    final stored = (await dao.getWorkoutById('a'))!;
    expect((stored.mood, stored.notes, stored.name), (2, null, 'A'));
    await expectLater(dao.saveMood('b', note: ''), throwsStateError);
  });

  test('the time ends the workout after its start', () async {
    final start = DateTime(2026, 6, 1, 18);
    await dao.insert(Workout(id: 'a', name: 'A', startedAt: start));
    await dao.insert(Workout(id: 'end', name: 'End', completedAt: start));
    await dao.insert(Workout(id: 'none', name: 'None'));

    await dao.saveMinutes('a', 45);
    await dao.saveMinutes('end', 20);

    final a = (await dao.getWorkoutById('a'))!;
    expect((a.startedAt, a.completedAt), (start, DateTime(2026, 6, 1, 18, 45)));
    final end = (await dao.getWorkoutById('end'))!;
    expect(
      (end.startedAt, end.completedAt),
      (start, DateTime(2026, 6, 1, 18, 20)),
    );
    await expectLater(dao.saveMinutes('none', 20), throwsStateError);
    await expectLater(dao.saveMinutes('missing', 20), throwsStateError);
  });

  test('a deletion with undo restores every row', () async {
    await dao.saveWithExercises(
      completedWorkout(
        DateTime(2026, 6, 1),
        id: 'a',
        exercises: [
          exerciseWith([done(5, 100)], workoutId: 'a'),
        ],
      ),
    );

    final undo = await dao.deleteWithUndo('a');
    expect(await countRows('WorkoutSet'), 0);
    await undo();

    expect(await countRows('Workout'), 1);
    expect(await countRows('WorkoutExercise'), 1);
    expect(await countRows('WorkoutSet'), 1);
  });

  test('deleting a workout removes its exercises and sets', () async {
    await dao.saveWithExercises(
      completedWorkout(
        DateTime(2026, 6, 1),
        id: 'a',
        exercises: [
          exerciseWith([done(5, 100)], workoutId: 'a'),
        ],
      ),
    );

    await dao.deleteWorkout('a');

    for (final table in ['Workout', 'WorkoutExercise', 'WorkoutSet']) {
      expect(await countRows(table), 0, reason: table);
    }
  });
}
