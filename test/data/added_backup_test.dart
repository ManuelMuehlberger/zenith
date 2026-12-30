import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:share_plus/share_plus.dart';
import 'package:zenith/data/profile_store.dart';
import 'package:zenith/data/real_stores.dart';
import 'package:zenith/data/session_store.dart';
import 'package:zenith/domain/backup_contents.dart';
import 'package:zenith/domain/history.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/session.dart';
import 'package:zenith/domain/stores.dart';
import 'package:zenith/services/database_helper.dart';
import 'package:zenith/services/export_import_service.dart';

import '../helpers/test_database.dart';
import '../services/merge/merge_fixtures.dart';
import 'store_fixtures.dart';

final class _Picked extends PlatformFile {
  _Picked(this.path);

  @override
  final String path;

  @override
  Never noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

/// Adding a backup through the stores of the app, as the pages see it.
void main() {
  useTestDatabase();

  late Directory folder;
  late String kept;
  late ExportImportService service;

  setUp(() {
    folder = Directory.systemTemp.createTempSync('zenith_added');
    kept = '${folder.path}/zenith_backup_2026-12-03_09-05.db';
    service = ExportImportService.withDependencies(
      databaseHelper: DatabaseHelper(),
      tempDirectoryProvider: () => folder,
      nowProvider: () => testTime,
      shareFiles: (files, {subject}) async {
        File(files.single.path).copySync(kept);
        return const ShareResult('', ShareResultStatus.success);
      },
      pickFile: ({required type}) async => _Picked(kept),
    );
  });
  tearDown(() => folder.deleteSync(recursive: true));

  Future<OpenBackup> open(RealStores stores) async {
    final (:result, :backup) = await stores.backup.open();
    expect(result, BackupResult.done);
    addTearDown(backup!.close);
    return backup;
  }

  /// 60 workouts up to today with records, an own exercise and body weights.
  Data training() {
    final data = Data()
      ..exercise('custom-sled', 'Sled')
      ..plan('p', 'Push', slugs: ['bench-press', 'squat'])
      ..plan('q', 'Sled day', slugs: ['custom-sled']);
    for (var i = 0; i < 60; i++) {
      final at = DateTime(2026, 12, 22, 9).subtract(Duration(days: 4 * i));
      data
        ..workout(
          'w$i',
          name: i.isEven ? 'Push' : 'Sled day',
          slugs: i.isEven ? ['bench-press', 'squat'] : ['custom-sled'],
          plan: i.isEven ? 'p' : 'q',
          at: at,
          // Heavier and heavier, with a step back now and then.
          kg: 100 - i * 1.25 + (i % 5 == 0 ? -10 : 0),
        )
        ..weight('k$i', at, 80 - i / 10);
    }
    return data;
  }

  Future<void> insert(Data data) async {
    final db = await DatabaseHelper().database;
    for (final MapEntry(key: table, value: rows) in data.rows.entries) {
      for (final row in rows) {
        await db.insert(table, row);
      }
    }
  }

  /// All numbers and medals the app works out from the data.
  List<Object?> shown(AppStores stores) {
    final insights = stores.insights;
    final achievements = insights.achievements();
    final life = insights.lifetime();
    final time = insights.workoutTime();
    List<Object?> bests(List<NewBest> list) => [
      for (final best in list)
        (best.exercise.id, best.kg, best.previousKg, best.date, best.count),
    ];
    return [
      ...bests(achievements.records),
      ...bests(achievements.newBests),
      for (final list in [
        achievements.weeksInARow,
        achievements.workouts,
        achievements.weightLifted,
      ])
        for (final one in list) (one.target, one.current, one.reachedOn),
      for (final one in achievements.timesBodyWeight)
        (one.factor, one.reachedOn, one.kg),
      for (final gold in insights.goldMoments())
        (
          gold.kind,
          gold.day,
          gold.number,
          gold.workoutId,
          gold.planId,
          gold.gainPercent,
        ),
      for (final id in ['bench-press', 'squat', 'custom-sled'])
        if (insights.bestOf(id) case final best?)
          (id, best.kg, best.date, best.count),
      insights.doneThisWeek,
      (life.workouts, life.kg, life.first),
      (time.totalWorkouts, time.perWeek, time.averageMinutes),
      for (final entry in insights.bodyWeight(Timeframe.all).entries)
        (entry.date, entry.kg),
      for (final frame in Timeframe.values) insights.volume(frame).total.value,
      for (final workout in stores.history.workouts) workout.id,
      for (final plan in stores.plans.plans)
        (plan.name, plan.lastDone, insights.workoutProgress(plan.id) != null),
    ];
  }

  test('medals, bests and weeks are as if all had always been here', () async {
    await insert(training());
    final stores = await openStores(backupService: service);
    final all = shown(stores);
    final live = await DatabaseHelper().databasePath;
    final full = '${folder.path}/full.db';
    await DatabaseHelper().close();
    File(live).copySync(full);
    // The backup lacks the last five, the phone the first forty and a plan.
    Future<void> lose(Iterable<PastWorkout> workouts) async {
      for (final workout in workouts.toList()) {
        await stores.history.delete(workout.id);
      }
    }

    await lose(stores.history.workouts.take(5));
    expect(await stores.backup.save(), BackupResult.done);
    await DatabaseHelper().close();
    File(full).copySync(live);
    await stores.load();
    await lose(stores.history.workouts.skip(20));
    await stores.plans.deletePlan('q');
    expect(shown(stores), isNot(all));

    final backup = await open(stores);
    final BackupContents(:onlyInBackup, :inBoth, :onlyOnPhone) =
        backup.contents;
    expect((onlyInBackup, inBoth, onlyOnPhone), (40, 15, 5));
    final undo = await backup.add();

    expect(shown(stores), all);
    expect(shown(await restart()), all);

    await undo!();
    expect(stores.history.workouts, hasLength(20));
  });

  group('a running workout', () {
    late RealStores stores;
    late RunningSessionStore session;

    setUp(() async {
      await insert(training());
      stores = await openStores(backupService: service);
      session = stores.session as RunningSessionStore;
      expect(await stores.backup.save(), BackupResult.done);
      for (final workout in stores.history.workouts.take(20).toList()) {
        await stores.history.delete(workout.id);
      }
      final plan = stores.plans.plans.firstWhere((plan) => plan.id == 'p');
      await session.start(plan);
      await session.logSet(
        session.current!.exercises.first.id,
        const SetEntry.strength(reps: 8, kg: 60),
      );
    });

    List<Object?> running() => [
      session.current!.id,
      session.current!.startedAt,
      for (final exercise in session.current!.exercises)
        for (final set in exercise.sets) (exercise.id, set.id, set.logged?.kg),
      session.rest?.endsAt,
      session.restSetId,
      session.trace == null,
    ];

    Future<List<Object?>> storedSession() async {
      final db = await DatabaseHelper().database;
      final id = session.current!.id;
      return [
        ...await db.query('Workout', where: 'id = ?', whereArgs: [id]),
        ...await db.query(
          'WorkoutExercise',
          where: 'workoutId = ?',
          whereArgs: [id],
        ),
        ...await db.rawQuery(
          'SELECT s.* FROM WorkoutSet s JOIN WorkoutExercise e '
          'ON e.id = s.workoutExerciseId WHERE e.workoutId = ?',
          [id],
        ),
      ].map((row) => row.toString()).toList();
    }

    test('goes on through adding and taking it back', () async {
      final before = running();
      final rows = await storedSession();
      final backup = await open(stores);
      expect(backup.contents.onlyInBackup, 20);

      final undo = await backup.add();

      expect(running(), before);
      expect(await storedSession(), rows);
      expect(stores.history.workouts, hasLength(60));

      // Training goes on before it is taken back.
      final exercise = session.current!.exercises.first;
      await session.logSet(
        exercise.id,
        const SetEntry.strength(reps: 7, kg: 62.5),
      );
      final logged = running();
      await undo!();

      expect(running(), logged);
      expect(stores.history.workouts, hasLength(40));
      final next = await restart();
      expect(
        next.session.current!.exercises.first.sets
            .map((set) => set.logged?.kg)
            .take(2),
        [60, 62.5],
      );
      await next.session.finish(const FinishDetails(minutes: 30));
      expect(next.history.workouts, hasLength(41));
    });

    test('is not replaced', () async {
      final before = running();
      final rows = await allRows();
      final backup = await open(stores);
      expect(await backup.replace(), BackupResult.running);
      expect(running(), before);
      expect(await allRows(), rows);
    });
  });

  test('a backup can still replace everything', () async {
    await insert(training());
    final stores = await openStores(backupService: service);
    final rows = await allRows();
    await stores.backup.save();
    await stores.history.delete('w1');
    await saveProfile(stores);
    final backup = await open(stores);
    expect(await backup.replace(), BackupResult.done);
    expect(await allRows(), rows);
    expect(stores.history.workouts, hasLength(60));
  });

  test('data that changed since is told, not added', () async {
    await insert(training());
    final stores = await openStores(backupService: service);
    await stores.backup.save();
    final undoFirst = await stores.history.delete('w1');
    await stores.history.delete('w2');
    final backup = await open(stores);
    expect(backup.contents.onlyInBackup, 2);
    await undoFirst();
    final rows = await allRows();

    expect(await backup.add(), isNull);

    expect(await allRows(), rows);
    expect(backup.contents.onlyInBackup, 1);
    expect(await backup.add(), isNotNull);
    expect(stores.history.workouts, hasLength(60));
  });

  test('the health app does not bring back what was taken back', () async {
    await insert(training());
    final gone = <String>[];
    final stores = await openStores(backupService: service);
    await stores.backup.save();
    final db = await DatabaseHelper().database;
    await db.delete('WeightEntry', where: "id = 'k3'");
    await stores.load();
    final backup = await open(stores);
    expect(backup.contents.bodyWeights, 1);
    final undo = await backup.add();
    (stores.profile as StoredProfileStore).onWeightsDeleted = (ids) async =>
        gone.addAll(ids);
    await undo!();
    expect(gone, ['k3']);
  });

  test('a file that is no backup is refused', () async {
    final stores = await openStores(backupService: service);
    await saveProfile(stores);
    File(kept).writeAsStringSync('text');
    final (:result, :backup) = await stores.backup.open();
    expect(result, BackupResult.notABackup);
    expect(backup, isNull);
  });
}
