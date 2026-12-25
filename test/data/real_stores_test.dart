import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/data/real_stores.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/session.dart';
import 'package:zenith/domain/stores.dart';
import 'package:zenith/services/export_import_service.dart';
import 'package:zenith/services/workout_session_service.dart';

import '../helpers/test_database.dart';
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
}

class _NoDebug implements DebugStore {
  @override
  Future<void> generateHistory() async {}

  @override
  Future<void> clearAll() async {}
}
