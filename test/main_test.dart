import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/data/backup_store.dart';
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
