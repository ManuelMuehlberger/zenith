import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:share_plus/share_plus.dart';
import 'package:zenith/data/backup_store.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/stores.dart';
import 'package:zenith/services/database_helper.dart';
import 'package:zenith/services/export_import_service.dart';

import '../helpers/test_database.dart';
import 'store_fixtures.dart';

final class _Picked extends PlatformFile {
  _Picked(this.path);

  @override
  final String path;

  @override
  Never noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

void main() {
  useTestDatabase();

  late Directory folder;
  String? picked;
  var picks = 0;
  var shared = const ShareResult('', ShareResultStatus.success);
  late ExportImportService service;

  setUp(() {
    folder = Directory.systemTemp.createTempSync('zenith_backup');
    picked = null;
    service = ExportImportService.withDependencies(
      databaseHelper: DatabaseHelper(),
      tempDirectoryProvider: () => folder,
      shareFiles: (files, {subject}) async {
        picked = '${folder.path}/kept.db';
        File(files.single.path).copySync(picked!);
        return shared;
      },
      pickFile: ({required type}) async {
        picks++;
        return picked == null ? null : _Picked(picked!);
      },
    );
  });
  tearDown(() => folder.deleteSync(recursive: true));

  test('all that touches the data rests the automatic backup', () async {
    final stores = await openStores(backupService: service);
    await saveProfile(stores);
    await finishWorkout(stores, await savedPlan(stores, 'Push'));
    var rests = 0;
    final store = StoredBackupStore(
      service: service,
      reload: stores.load,
      reloadAdded: stores.loadAdded,
      rest: <T>(action) {
        rests++;
        return action();
      },
    );
    await store.save();
    expect(rests, 1);
    await stores.history.delete(stores.history.workouts.single.id);
    final opened = (await store.open()).backup!;
    expect(rests, 2);
    final undo = (await opened.add())!;
    expect(rests, 3);
    expect(stores.history.workouts, hasLength(1));
    await undo();
    expect(rests, 4);
    expect(stores.history.workouts, isEmpty);
    await opened.close();
    final again = (await store.open()).backup!;
    expect(await again.replace(), BackupResult.done);
    expect(rests, 6);
    expect(await store.restore(), BackupResult.done);
    expect(rests, 7);

    // An earlier day is opened by the automatic backup itself.
    final day = await store.openWritten((path) async {
      await File(picked!).copy(path);
    }, savedAt: DateTime(2026, 5));
    expect(day.result, BackupResult.done);
    expect(day.backup!.contents.savedAt, DateTime(2026, 5));
    expect(day.backup!.contents.inBoth, 1);
    expect(rests, 7);
    await day.backup!.close();
    final broken = await store.openWritten(
      (path) => File(path).writeAsString('no database'),
    );
    expect(broken.result, isNot(BackupResult.done));
  });

  test('a restored backup brings everything back', () async {
    final stores = await openStores(backupService: service);
    await saveProfile(stores);
    final travel = await stores.plans.createFolder('Travel');
    final plan = await savedPlan(stores, 'Push', folderId: travel.id);
    await finishWorkout(stores, plan);
    await stores.profile.saveBodyWeight(78);
    final rows = await allRows();
    expect(await stores.backup.save(), BackupResult.done);

    await saveProfile(stores, profile: const Profile(name: 'Sam'));
    await stores.plans.deletePlan(plan.id);
    await stores.history.delete(stores.history.workouts.single.id);

    expect(await stores.backup.restore(), BackupResult.done);

    expect(await allRows(), rows);
    expect(stores.profile.profile!.name, 'Alex');
    expect(stores.plans.plans.single.name, 'Push');
    expect(stores.plans.folders.single.name, 'Travel');
    expect(stores.history.workouts.single.name, 'Push');
    expect(stores.insights.bodyWeight(Timeframe.days7).latestKg, 78);
    expect(stores.session.current, isNull);
  });

  test('a restore refuses while a workout runs, before the picker', () async {
    final stores = await openStores(backupService: service);
    await saveProfile(stores);
    final plan = await savedPlan(stores, 'Push');
    expect(await stores.backup.save(), BackupResult.done);
    await stores.session.start(plan);
    final running = stores.session.current!;
    await stores.session.logSet(
      running.exercises.single.id,
      const SetEntry.strength(reps: 8, kg: 60),
    );
    final rows = await allRows();
    picks = 0;

    expect(await stores.backup.restore(), BackupResult.running);

    expect(picks, 0);
    expect(await allRows(), rows);
    expect(stores.session.current!.id, running.id);
  });

  test('closing the share sheet or the picker is no result', () async {
    final stores = await openStores(backupService: service);
    expect(await stores.backup.restore(), BackupResult.cancelled);
    shared = const ShareResult('', ShareResultStatus.dismissed);
    addTearDown(
      () => shared = const ShareResult('', ShareResultStatus.success),
    );

    expect(await stores.backup.save(), BackupResult.cancelled);
    expect(stores.phone!.lastBackup, isNull);

    shared = const ShareResult('', ShareResultStatus.success);
    expect(await stores.backup.save(), BackupResult.done);
    expect(stores.phone!.lastBackup, isNotNull);
  });

  test('refused files say why and change nothing', () async {
    final stores = await openStores(backupService: service);
    await saveProfile(stores);
    final file = File('${folder.path}/wrong.db')..writeAsStringSync('text');
    picked = file.path;
    expect(await stores.backup.restore(), BackupResult.notABackup);

    await stores.backup.save();
    final newer = await DatabaseHelper().database;
    await newer.execute(
      'PRAGMA user_version = ${DatabaseHelper.schemaVersion + 1}',
    );
    await DatabaseHelper().close();
    final live = await DatabaseHelper().databasePath;
    picked = File(live).copySync('${folder.path}/newer.db').path;
    await (await DatabaseHelper().database).execute(
      'PRAGMA user_version = ${DatabaseHelper.schemaVersion}',
    );
    expect(await stores.backup.restore(), BackupResult.tooNew);

    picked = (File(
      '${folder.path}/broken.db',
    )..writeAsStringSync('SQLite format 3\u0000 and nothing else')).path;
    expect(await stores.backup.restore(), BackupResult.failed);

    picked = '${folder.path}/missing.db';
    expect(await stores.backup.restore(), BackupResult.failed);
    expect(stores.profile.profile!.name, 'Alex');
  });

  test('a picked file is compared, or why it is not', () async {
    final stores = await openStores(backupService: service);
    await saveProfile(stores);
    await finishWorkout(stores, await savedPlan(stores, 'Push'));
    var opened = await stores.backup.open();
    expect(opened.result, BackupResult.cancelled);
    expect(opened.backup, isNull);

    await stores.backup.save();
    opened = await stores.backup.open();
    expect(opened.result, BackupResult.done);
    expect(opened.backup!.contents.inBoth, 1);
    expect(opened.backup!.contents.hasNothingNew, isTrue);
    await opened.backup!.close();

    picked = '${folder.path}/missing.db';
    opened = await stores.backup.open();
    expect(opened.result, BackupResult.failed);
    expect(opened.backup, isNull);
  });

  test('a failed start restores a file and says how it went', () async {
    final stores = await openStores(backupService: service);
    await saveProfile(stores);
    expect(await restoreDatabaseFile(service: service), BackupResult.cancelled);
    await stores.backup.save();

    expect(await restoreDatabaseFile(service: service), BackupResult.done);

    File(picked!).writeAsStringSync('text');
    expect(
      await restoreDatabaseFile(service: service),
      BackupResult.notABackup,
    );
  });

  test('the file of a failed start is saved without reading it', () async {
    final path = await DatabaseHelper().databasePath;
    await DatabaseHelper().close();
    File(path).writeAsStringSync('not a database');

    expect(await saveDatabaseFile(service: service), BackupResult.done);
    expect(File(picked!).readAsStringSync(), 'not a database');

    File(path).deleteSync();
    expect(await saveDatabaseFile(service: service), BackupResult.failed);
  });

  test('a backup that cannot be written fails', () async {
    final stores = await openStores(
      backupService: ExportImportService.withDependencies(
        databaseHelper: DatabaseHelper(),
        shareFiles: (files, {subject}) async => throw StateError('no sheet'),
        tempDirectoryProvider: () => folder,
      ),
    );

    expect(await stores.backup.save(), BackupResult.failed);
  });
}
