import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/models/workout.dart';
import 'package:zenith/models/workout_achievement.dart';
import 'package:zenith/services/dao/workout_dao.dart';
import 'package:zenith/services/insights/cache/insights_cache_store.dart';
import 'package:zenith/services/insights_service.dart';
import 'package:zenith/services/workout_service.dart';
import 'package:zenith/services/workout_template_service.dart';

import '../helpers/test_database.dart';

void main() {
  useTestDatabase();

  final service = WorkoutService.instance;

  setUp(() async {
    await InsightsService.instance.clearCache();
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

  Future<void> storeUnfinished(DateTime startedAt) => WorkoutDao().insert(
    Workout(
      name: 'Running',
      status: WorkoutStatus.inProgress,
      startedAt: startedAt,
    ),
  );

  test('loads workouts with exercises, sets and achievements', () async {
    await store('a', DateTime(2026, 6, 1), exercises: 2);
    await store('b', DateTime(2026, 6, 2));

    await service.rebuildAchievementsForCompletedWorkouts();

    expect(service.getWorkoutById('a')!.totalSets, 4);
    expect(service.getWorkoutById('b')!.totalWeight, 1050);
    expect(service.getWorkoutById('a')!.achievements, isNotEmpty);
    expect(service.getWorkoutById('missing'), isNull);
  });

  test('a failed load keeps the history that was loaded before', () async {
    await store('a', DateTime(2026, 6, 1));
    await service.loadData();
    await dropTable('WorkoutSet');

    await service.loadData();

    expect(service.workouts.single.totalSets, 2);
  });

  test('sorts by start, newest first', () async {
    await store('old', DateTime(2026, 6, 1));
    await store('new', DateTime(2026, 6, 3));
    await store('middle', DateTime(2026, 6, 2));

    final workouts = await service.getWorkoutsSortedByStartedAt();

    expect(workouts.map((w) => w.id), ['new', 'middle', 'old']);
  });

  test('the calendar shows completed workouts only', () async {
    final day = DateTime(2026, 6, 2);
    await store('morning', DateTime(2026, 6, 2, 0, 1));
    await store('evening', DateTime(2026, 6, 2, 23, 59));
    await store('before', DateTime(2026, 6, 1, 23, 59));
    await storeUnfinished(DateTime(2026, 6, 2, 12));
    await storeUnfinished(DateTime(2026, 6, 5));

    final onDay = await service.getWorkoutsForDate(day);

    expect(onDay.map((w) => w.id), ['evening', 'morning']);
    expect(await service.getDatesWithWorkouts(), [DateTime(2026, 6, 1), day]);
  });

  test('rebuilding awards each workout for what came before it', () async {
    await store('second', DateTime(2026, 6, 2));
    await store('first', DateTime(2026, 6, 1));
    await storeUnfinished(DateTime(2026, 5, 1));

    expect(await service.rebuildAchievementsForCompletedWorkouts(), 2);

    bool isFirst(String id) => service
        .getWorkoutById(id)!
        .achievements
        .any((a) => a.type == WorkoutAchievementType.firstWorkout);
    expect((isFirst('first'), isFirst('second')), (true, false));
  });

  test('deleting a workout removes everything stored for it', () async {
    await store('a', DateTime(2026, 6, 1));
    await store('b', DateTime(2026, 6, 2));
    await service.rebuildAchievementsForCompletedWorkouts();

    await service.deleteWorkout('a');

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

    await expectLater(service.deleteWorkout('a'), throwsException);

    expect(service.workouts, hasLength(1));
    expect(await countRows('WorkoutSet'), 2);
  });

  test('clearing removes all workouts but no templates', () async {
    final templates = WorkoutTemplateService.instance;
    final template = await templates.createWorkoutTemplate(name: 'Push');
    await templates.saveTemplateExercises(template.id, [
      exerciseWith([goal(10, 60)]),
    ]);
    await store('a', DateTime(2026, 6, 1));
    await service.rebuildAchievementsForCompletedWorkouts();

    await service.clearUserWorkouts();

    expect(service.workouts, isEmpty);
    expect(await countRows('Workout'), 0);
    expect(await countRows('WorkoutAchievement'), 0);
    expect(
      (await templates.getTemplateExercises(template.id)).single.sets,
      hasLength(1),
    );
    expect(await countRows('WorkoutSet'), 1);
  });

  test('deleting and clearing discard the cached insights', () async {
    const feedCache = InsightsCacheStore(cacheKey: 'insight_feed_cache');
    Future<int> sessions() async =>
        (await InsightsService.instance.getExerciseInsights(
          exerciseName: 'bench-press',
        )).totalSessions;
    Future<void> cacheFeed() => feedCache.save(
      cache: {'entry': <String, dynamic>{}},
      lastUpdate: DateTime.now(),
    );
    await store('a', DateTime(2026, 6, 1));
    await store('b', DateTime(2026, 6, 2));
    expect(await sessions(), 2);
    await cacheFeed();

    await service.deleteWorkout('a');
    expect(await sessions(), 1);
    expect(await feedCache.load(), isNull);
    await cacheFeed();

    await service.clearUserWorkouts();
    expect(await sessions(), 0);
    expect(await feedCache.load(), isNull);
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
