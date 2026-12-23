import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/models/workout.dart';
import 'package:zenith/models/workout_achievement.dart';
import 'package:zenith/services/dao/workout_achievement_dao.dart';
import 'package:zenith/services/dao/workout_dao.dart';
import 'package:zenith/services/workout_service.dart';

import '../helpers/test_database.dart';

void main() {
  useTestDatabase();

  final service = WorkoutService.instance;

  setUp(() async {
    await service.loadData();
  });

  Future<void> store(String id, DateTime startedAt, {int exercises = 1}) =>
      WorkoutDao().saveWithExercises(
        completedWorkout(
          startedAt,
          id: id,
          exercises: [
            for (var i = 0; i < exercises; i++)
              exerciseWith([done(5, 100), done(5, 110)], workoutId: id),
          ],
        ),
      );

  Future<void> award(String id) =>
      WorkoutAchievementDao().replaceAchievementsForWorkout(id, [
        WorkoutAchievement(
          workoutId: id,
          ruleId: 'first_workout',
          type: WorkoutAchievementType.firstWorkout,
          title: 'First Workout',
          reason: 'Completed your first workout ever.',
          earnedAt: DateTime(2026, 6, 1),
        ),
      ]);

  Workout loaded(String id) =>
      service.workouts.singleWhere((workout) => workout.id == id);

  test('loads workouts with exercises, sets and achievements', () async {
    await store('a', DateTime(2026, 6, 1), exercises: 2);
    await store('b', DateTime(2026, 6, 2));

    await award('a');

    await service.loadData();

    expect(loaded('a').totalSets, 4);
    expect(loaded('b').totalWeight, 1050);
    expect(loaded('a').achievements.single.title, 'First Workout');
    expect(loaded('b').achievements, isEmpty);
  });

  test('a failed load keeps the history that was loaded before', () async {
    await store('a', DateTime(2026, 6, 1));
    await service.loadData();
    await dropTable('WorkoutSet');

    await service.loadData();

    expect(service.workouts.single.totalSets, 2);
  });

  test('deleting a workout removes everything stored for it', () async {
    await store('a', DateTime(2026, 6, 1));
    await store('b', DateTime(2026, 6, 2));
    await award('a');

    await service.deleteWithUndo('a');

    expect(service.workouts.map((w) => w.id), ['b']);
    expect(await countRows('Workout'), 1);
    expect(await countRows('WorkoutExercise'), 1);
    expect(await countRows('WorkoutSet'), 2);
    expect(await countRows('WorkoutAchievement', "workoutId = 'a'"), 0);
  });

  test('a failed delete changes nothing', () async {
    await store('a', DateTime(2026, 6, 1));
    await service.loadData();
    await failWritesTo('Workout', operation: 'DELETE');

    await expectLater(service.deleteWithUndo('a'), throwsException);

    expect(service.workouts, hasLength(1));
    expect(await countRows('WorkoutSet'), 2);
  });

  test('reload throws where loading only keeps the old history', () async {
    await store('a', DateTime(2026, 6, 1));
    await service.reload();
    await dropTable('WorkoutSet');

    await expectLater(service.reload(), throwsException);

    expect(service.workouts, hasLength(1));
  });

  test('mood and note are saved, and a deletion can be undone', () async {
    await store('a', DateTime(2026, 6, 1));
    await service.loadData();

    await service.saveMood('a', mood: 5, note: 'Strong');
    final undo = await service.deleteWithUndo('a');
    expect(service.workouts, isEmpty);
    await undo();

    final workout = service.workouts.single;
    expect((workout.mood, workout.notes), (5, 'Strong'));
    expect(workout.totalSets, 2);
    await expectLater(service.saveMood('b', note: ''), throwsStateError);
  });

  test('a saved time is read back', () async {
    await store('a', DateTime(2026, 6, 1));
    await service.loadData();

    await service.saveMinutes('a', 25);

    final workout = service.workouts.single;
    expect(
      workout.completedAt!.difference(workout.startedAt!),
      const Duration(minutes: 25),
    );
    await expectLater(service.saveMinutes('b', 25), throwsStateError);
  });

  test('sets of an exercise are changed, only in its workout', () async {
    await store('a', DateTime(2026, 6, 1));
    await service.loadData();
    final exercise = service.workouts.single.exercises.single;

    await service.changeSets('a', exercise.id, (sets) => [sets.last]);

    expect(service.workouts.single.totalSets, 1);
    expect(service.workouts.single.exercises.single.sets.single.setIndex, 0);
    await expectLater(
      service.changeSets('b', exercise.id, (sets) => sets),
      throwsStateError,
    );
  });
}
