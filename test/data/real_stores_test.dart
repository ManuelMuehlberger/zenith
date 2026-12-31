import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/data/real_stores.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/plan_changes.dart';
import 'package:zenith/domain/session.dart';
import 'package:zenith/domain/stores.dart';
import 'package:zenith/services/database_helper.dart';
import 'package:zenith/services/exercise_switch_service.dart';
import 'package:zenith/services/export_import_service.dart';
import 'package:zenith/services/sync/part.dart';
import 'package:zenith/services/sync/sync_store.dart';
import 'package:zenith/services/workout_session_service.dart';

import '../helpers/test_database.dart';
import 'fake_health.dart';
import 'store_fixtures.dart';

class _Restored implements ExportImportService {
  _Restored(this.restored);
  final Future<void> Function() restored;

  @override
  Future<bool> importData() async {
    await restored();
    return true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  useTestDatabase();

  test('the body weight of finishing replaces the one of that day', () async {
    final stores = await openStores();
    await saveProfile(stores);
    await stores.profile.saveBodyWeight(78);
    await stores.session.start(await savedPlan(stores, 'Push'));
    await stores.session.logSet(
      stores.session.current!.exercises.single.id,
      const SetEntry.strength(reps: 8, kg: 60),
    );

    await stores.session.finish(
      const FinishDetails(minutes: 30, bodyWeightKg: 79),
    );

    expect(await countRows('WeightEntry'), 1);
    expect(stores.insights.bodyWeight(Timeframe.days7).latestKg, 79);
  });

  test('keeping a switch changes the plan, undo only that', () async {
    final stores = await openStores();
    await saveProfile(stores);
    final plan = await savedPlan(
      stores,
      'Push',
      slugs: ['bench-press', 'overhead-press'],
    );
    await stores.session.start(plan);
    final [bench, press] = stores.session.current!.exercises;
    await stores.session.swapExercise(bench.id, bundled(stores, 'leg-press'));
    final switched = stores.session.current!.exercises.first;
    await stores.session.logSet(
      switched.id,
      const SetEntry.strength(reps: 6, kg: 140),
    );
    await stores.session.removeExercise(press.id);
    await stores.session.addExercise(bundled(stores, 'squat'));
    await stores.session.logSet(
      stores.session.current!.exercises.last.id,
      const SetEntry.strength(reps: 5, kg: 90),
    );
    final changes = planChanges(
      stores.session.trace!,
      stores.session.current!.exercises,
      plan,
    );
    await stores.session.finish(const FinishDetails(minutes: 30));

    List<String> workouts() => [
      for (final e in stores.plans.plans.single.exercises)
        '${e.exercise.id} ${e.sets.length} x ${e.sets.first.kg}',
    ];
    final before = workouts();
    final back = stores.plans.restorerOf(plan.id)!;
    await stores.plans.savePlan(
      withChanges(plan, changes, plannedFor: stores.plans.plannedFor),
    );

    // Each with the weight of today, the new one as it was done.
    expect(workouts(), ['leg-press 3 x 140.0', 'squat 1 x 90.0']);
    await ExerciseSwitchService.instance.load();
    final learned = ExerciseSwitchService.instance.switches.length;

    await back();

    expect(workouts(), before);
    expect(stores.history.workouts, hasLength(1));
    await ExerciseSwitchService.instance.load();
    expect(ExerciseSwitchService.instance.switches, hasLength(learned));
    expect(learned, 1);
  });

  test('a repeated workout knows its plan', () async {
    final stores = await openStores();
    await saveProfile(stores);
    final plan = await savedPlan(stores, 'Push');
    await finishWorkout(stores, plan);

    await stores.session.repeat(stores.history.workouts.single);

    expect(stores.session.trace!.holders.values, [plan.exercises.single.id]);
    await stores.session.discard();
  });

  test('the last backup is there after the next start', () async {
    final stores = await openStores();
    expect(stores.phone!.lastBackup, isNull);
    await stores.phone!.noteBackup();

    final next = await restart();

    expect(next.phone!.lastBackup, isNotNull);
  });

  test('a running workout is there after the next start', () async {
    final stores = await openStores();
    await stores.session.start(await savedPlan(stores, 'Push'));

    final next = await restart();

    expect(next.session.current!.name, 'Push');
    expect(next.history.workouts, isEmpty);
    await next.session.discard();
  });

  test('the cover of the live card is drawn from the picture folder', () async {
    await openStores();
    final folders = <String?>[];
    final stores = realStores(
      now: () => testTime,
      drawCover: (cover, folder) async {
        folders.add(folder);
        return null;
      },
    );
    addTearDown(stores.dispose);
    await stores.load();
    await stores.session.startEmpty();
    await pumpEventQueue();

    expect(folders.toSet(), {stores.plans.coverFolder});
    expect(folders.single, isNotNull);
    expect(stores.liveTarget!.value, isNull);
    await stores.session.discard();
  });

  test('a running workout that cannot be read fails the start', () async {
    final stores = await openStores();
    await stores.session.start(await savedPlan(stores, 'Push'));
    await WorkoutSessionService.instance.clearActiveSession();
    await dropTable('WorkoutSet');

    await expectLater(stores.load(), throwsException);
  });

  test('a restore that cannot be read is reported', () async {
    var reported = 0;
    final stores = await openStores();
    final broken = realStores(
      backupService: _Restored(() => dropTable('WorkoutTemplate')),
      onReloadFailed: () => reported++,
    );
    addTearDown(broken.dispose);
    await stores.load();

    expect(await broken.backup.restore(), BackupResult.done);
    expect(reported, 1);
  });

  test('reading what was added leaves the running workout alone', () async {
    final stores = await openStores();
    await saveProfile(stores);
    await stores.session.start(await savedPlan(stores, 'Push'));
    final running = stores.session.current;
    await writeWorkout(stores, 'old', DateTime(2026, 12, 1));

    await stores.loadAdded();

    expect(stores.history.workouts.single.id, 'old');
    expect(stores.session.current!.id, running!.id);
    expect(stores.session.current!.startedAt, running.startedAt);
  });

  test('there are debug tools only when they are given', () async {
    final stores = await openStores();
    expect(stores.debug, isNull);
    Future<void> Function()? reload;
    final debug = realStores(
      debug: (read) {
        reload = read;
        return _NoDebug();
      },
    );
    addTearDown(debug.dispose);

    expect(debug.debug, isA<_NoDebug>());
    await reload!();
    expect(debug.exercises.all, isNotEmpty);
  });

  test('starts without a health app', () async {
    final stores = await openStores();

    expect(stores.health!.isAvailable, isFalse);
    expect(stores.health!.isOn, isFalse);
  });

  test('the health app brings back no weight deleted elsewhere', () async {
    final health = FakeHealth();
    final stores = realStores(now: () => testTime, healthBridge: health);
    await stores.load();
    await saveProfile(stores);
    final db = await DatabaseHelper().database;
    await SyncStore.create(db);
    await SyncStore.writeBook(db, {
      'weight/health:gone': Part('000000001-0000-${'a' * 16}', null),
    });
    health
      ..scale(testTime.subtract(const Duration(days: 1)), 80, id: 'gone')
      ..scale(testTime.subtract(const Duration(hours: 1)), 81, id: 'here');
    await stores.health!.turnOn(withOlder: true);
    await pumpEventQueue(times: 60);
    expect(
      [for (final row in await db.query('WeightEntry')) row['value']],
      [81],
    );
    stores.dispose();
  });

  test('a start on unreadable data fails', () async {
    final stores = await openStores();
    await dropTable('WorkoutTemplate');

    await expectLater(stores.load(), throwsException);
  });

  test('a switched machine shows in the running workout', () async {
    final stores = await openStores();
    await stores.session.startEmpty();
    await stores.session.addExercise(bundled(stores, 'leg-press'));

    await stores.exercises.setLoadsPlates('leg-press', false);
    await pumpEventQueue(times: 100);

    final running = stores.session.current!.exercises.single;
    expect(running.exercise.loadsPlates, isFalse);
    await stores.session.discard();
  });

  test('starting lighter changes no plan and no past workout', () async {
    final stores = await openStores();
    await saveProfile(stores);
    final plan = await savedPlan(
      stores,
      'Push',
      slugs: ['bench-press', 'leg-press', 'assisted-pull-up'],
    );
    testTime = DateTime(2026, 8, 20, 18);
    await stores.session.start(plan);
    for (final exercise in stores.session.current!.exercises) {
      for (var set = 0; set < 3; set++) {
        await stores.session.logSet(
          exercise.id,
          const SetEntry.strength(reps: 8, kg: 60),
        );
      }
    }
    await stores.session.finish(const FinishDetails(minutes: 45));
    testTime = DateTime(2026, 12, 22, 18);
    final before = await allRows();

    List<double> firsts(RunningWorkout workout) => [
      for (final exercise in workout.exercises) exercise.sets.first.planned.kg,
    ];

    await stores.session.start(plan);
    expect(stores.session.lighter, (days: 124, percent: 10));
    // Help stays as it is.
    expect(firsts(stores.session.current!), [55, 55, 60]);
    await stores.session.chooseLighter(20);
    await stores.session.chooseLighter(0);
    expect(firsts(stores.session.current!), [60, 60, 60]);
    await stores.session.chooseLighter(20);
    final bench = stores.session.current!.exercises.first;
    await stores.session.addSet(bench.id);
    await stores.session.logSet(
      bench.id,
      SetEntry.strength(reps: 8, kg: bench.sets.first.planned.kg),
    );
    expect(
      planChanges(
        stores.session.trace!,
        stores.session.current!.exercises,
        plan,
      ),
      isEmpty,
    );
    await stores.session.finish(const FinishDetails(minutes: 30));

    final after = await allRows();
    for (final table in before.keys) {
      final ids = {for (final row in before[table]!) row['position']};
      final kept = after[table]!.where((row) => ids.contains(row['position']));
      expect(kept.toList(), before[table], reason: table);
    }
    // The next one starts with what was lifted, as after any workout.
    testTime = DateTime(2026, 12, 24, 18);
    await stores.session.start(plan);
    expect(stores.session.lighter, isNull);
    expect(firsts(stores.session.current!).first, 47.5);
    await stores.session.discard();
  });
}

class _NoDebug implements DebugStore {
  @override
  Future<void> generateHistory() async {}

  @override
  Future<void> clearAll() async {}
}
