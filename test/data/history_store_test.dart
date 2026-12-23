import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/models/workout_achievement.dart';
import 'package:zenith/services/dao/workout_achievement_dao.dart';

import '../helpers/test_database.dart';
import 'store_fixtures.dart';

void main() {
  useTestDatabase();

  List<int> reps(List<SetEntry> sets) => [for (final set in sets) set.reps];

  test('completed workouts with their logged sets, newest first', () async {
    final stores = await openStores();
    await writeWorkout(stores, 'morning', DateTime(2026, 12, 1, 7));
    await writeWorkout(stores, 'evening', DateTime(2026, 12, 1, 19));

    final workouts = stores.history.workouts;

    expect(workouts.map((w) => w.id), ['evening', 'morning']);
    expect(workouts.first.minutes, 60);
    expect(reps(workouts.first.exercises.single.sets), [8]);
    expect(identical(stores.history.workouts, workouts), isTrue);
  });

  test('sets are corrected, added and removed', () async {
    final stores = await openStores();
    await writeWorkout(stores, 'a', DateTime(2026, 12, 1));
    final exercise = stores.history.workouts.single.exercises.single;
    Future<void> correct(List<SetEntry> sets) =>
        stores.history.correctSets('a', exercise.id, sets);
    List<SetEntry> stored() =>
        stores.history.workouts.single.exercises.single.sets;

    await correct(const [
      SetEntry.strength(reps: 9, kg: 60),
      SetEntry.strength(reps: 7, kg: 55),
    ]);

    expect(reps(stored()), [9, 7]);
    // The set that was never logged stays.
    expect(await countRows('WorkoutSet'), 3);
    expect(await countRows('WorkoutSet', 'isCompleted = 0'), 1);

    await correct(const [SetEntry.strength(reps: 9, kg: 60)]);
    expect(reps(stored()), [9]);

    await correct(const []);
    expect(stores.history.workouts.single.exercises, isEmpty);
  });

  test('mood and note are saved and cleared', () async {
    final stores = await openStores();
    await writeWorkout(stores, 'a', DateTime(2026, 12, 1));

    await stores.history.saveMood('a', mood: 4, note: 'Good');
    final saved = (await restart()).history.workouts.single;
    expect((saved.mood, saved.note), (4, 'Good'));

    await stores.history.saveMood('a');
    final cleared = stores.history.workouts.single;
    expect((cleared.mood, cleared.note), (null, ''));
    await expectLater(stores.history.saveMood('missing'), throwsStateError);
  });

  test('a deleted workout comes back exactly as it was', () async {
    final stores = await openStores();
    await writeWorkout(stores, 'a', DateTime(2026, 12, 1));
    await writeWorkout(stores, 'b', DateTime(2026, 12, 2));
    await WorkoutAchievementDao().replaceAchievementsForWorkout('a', [
      WorkoutAchievement(
        workoutId: 'a',
        ruleId: 'first',
        type: WorkoutAchievementType.values.first,
        title: 'First',
        reason: 'First',
        earnedAt: DateTime(2026, 12, 1),
        metrics: const {},
      ),
    ]);
    final before = await allRows();

    final undo = await stores.history.delete('a');

    expect(stores.history.workouts.map((w) => w.id), ['b']);
    expect(await countRows('WorkoutSet'), 2);
    await undo();
    await undo();
    expect(await allRows(), before);
    expect(stores.history.workouts.map((w) => w.id), ['b', 'a']);
    await expectLater(stores.history.delete('missing'), throwsStateError);
  });

  test('a refused write leaves the history as before', () async {
    final stores = await openStores();
    await writeWorkout(stores, 'a', DateTime(2026, 12, 1));
    final exercise = stores.history.workouts.single.exercises.single;
    final before = await allRows();
    await failWritesTo('WorkoutSet', operation: 'UPDATE');
    await failWritesTo('Workout', operation: 'DELETE');

    await expectLater(
      stores.history.correctSets('a', exercise.id, const [
        SetEntry.strength(reps: 1, kg: 1),
        SetEntry.strength(reps: 2, kg: 2),
      ]),
      throwsException,
    );
    await expectLater(stores.history.delete('a'), throwsException);

    expect(await allRows(), before);
    expect(reps(stores.history.workouts.single.exercises.single.sets), [8]);
  });

  test('a finished workout appears and counts', () async {
    final stores = await openStores();
    await saveProfile(stores);
    final plan = await savedPlan(stores, 'Push');
    var told = 0;
    stores.insights.addListener(() => told++);

    final id = await finishWorkout(stores, plan);
    testTime = testTime.add(const Duration(minutes: 1));
    final second = await finishWorkout(stores, plan);

    expect(told, greaterThan(0));
    expect(stores.history.workouts.map((w) => w.id), [second, id]);
    expect(stores.insights.doneThisWeek, 2);
    expect(stores.plans.plans.single.lastDone, testTime);
  });
}
