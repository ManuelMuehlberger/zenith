import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/data/backup_store.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/stores.dart';
import 'package:zenith/main.dart';
import 'package:zenith/services/database_helper.dart';
import 'package:zenith/services/export_import_service.dart';
import 'package:zenith/services/live_workout_notification_service.dart';
import 'package:zenith/services/workout_session_service.dart';

import 'helpers/test_database.dart';

void main() {
  useTestDatabase();

  setUp(() {
    WorkoutSessionService.instance.notificationService = FakeNotifications();
  });
  tearDown(() {
    WorkoutSessionService.instance.notificationService =
        LiveWorkoutNotificationService();
  });

  test('a fresh install opens without a profile', () async {
    final app = await openZenith(() {});
    addTearDown(app.dispose);

    expect(app.stores.profile.profile, isNull);
    expect(app.stores.exercises.all, hasLength(310));
    expect(app.stores.plans.plans, isEmpty);
    // Tests run as a debug build.
    expect(app.stores.debug, isNotNull);
  });

  test('a restore replaces a damaged file, and the app starts', () async {
    final folder = Directory.systemTemp.createTempSync('zenith_main');
    addTearDown(() => folder.deleteSync(recursive: true));
    await (await openZenith(() {})).stores.plans.createFolder('Travel');
    await DatabaseHelper().close();
    final live = await DatabaseHelper().databasePath;
    final backup = File(live).copySync('${folder.path}/backup.db');
    File(live).writeAsStringSync('damaged' * 500);
    final junk = File('${folder.path}/junk.db')..writeAsStringSync('junk');
    String? picked;
    final service = ExportImportService.withDependencies(
      databaseHelper: DatabaseHelper(),
      pickFile: ({required type}) async =>
          picked == null ? null : _Picked(picked!),
      reloadServices: () async {},
    );
    Future<BackupResult> restore() => restoreDatabaseFile(service: service);

    await expectLater(openZenith(() {}), throwsException);
    expect(await restore(), BackupResult.cancelled);
    picked = junk.path;
    expect(await restore(), BackupResult.notABackup);
    expect(File(live).readAsStringSync(), 'damaged' * 500);

    picked = backup.path;
    expect(await restore(), BackupResult.done);
    final app = await openZenith(() {});
    addTearDown(app.dispose);
    expect(app.stores.plans.folders.single.name, 'Travel');
  });

  test('a start brings back data that is gone', () async {
    final first = await openZenith(() {});
    await first.stores.profile.save(
      const Profile(
        name: 'Sam',
        figure: FigureShape.female,
        unit: WeightUnit.kg,
        weeklyGoal: 3,
      ),
    );
    first.dispose();
    (await openZenith(() {})).dispose();
    // Android deletes a database in which a query meets damage.
    await DatabaseHelper().close();
    File(await DatabaseHelper().databasePath).deleteSync();

    final app = await openZenith(() {});
    addTearDown(app.dispose);

    expect(app.stores.profile.profile?.name, 'Sam');
  });

  test('a start on unreadable data fails', () async {
    await dropTable('WorkoutTemplate');

    await expectLater(openZenith(() {}), throwsException);

    // Its file can still be saved, which needs nothing to be read.
    final folder = Directory.systemTemp.createTempSync('zenith_main');
    addTearDown(() => folder.deleteSync(recursive: true));
    final saved = await saveDatabaseFile(
      service: ExportImportService.withDependencies(
        databaseHelper: DatabaseHelper(),
        tempDirectoryProvider: () => folder,
        shareFiles: (files, {subject}) async => null,
      ),
    );
    expect(saved, BackupResult.done);
  });
}

final class _Picked extends PlatformFile {
  _Picked(this.path);

  @override
  final String path;

  @override
  Never noSuchMethod(Invocation invocation) => throw UnimplementedError();
}
