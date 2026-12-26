import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app_start.dart';
import 'app/live_cover.dart';
import 'data/backup_store.dart';
import 'data/phone_store.dart';
import 'data/real_stores.dart';
import 'dev/debug_data.dart'; // policy: allow-boundary the debug section of Profile
import 'domain/stores.dart';
import 'services/app_startup_service.dart';
import 'services/export_import_service.dart';
import 'utils/app_logger.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  configureAppLogging(level: kDebugMode ? Level.FINE : Level.INFO);

  final logger = Logger('ZenithApp');
  logger.info('Starting application shell');
  runApp(
    const AppStart(
      open: openZenith,
      readAppearance: StoredPhoneStore.readAppearance,
      saveBackup: saveDatabaseFile,
      restoreBackup: restoreDatabaseFile,
    ),
  );
}

/// One start of the app on the stored data. Throws if it cannot be read.
// policy: allow-public-api the app and its end-to-end tests start with it.
Future<OpenedApp> openZenith(
  VoidCallback onReadFailed, {
  Clock now = DateTime.now,
  ExportImportService? backupService,
}) async {
  await AppStartupService.instance.prepareData();
  final stores = realStores(
    now: now,
    backupService: backupService,
    onReloadFailed: onReadFailed,
    drawCover: drawLiveCover,
    // For now also in release builds, to test them with made up training.
    debug: (reload) => DebugData(reload: reload, now: now),
  );
  try {
    await stores.load();
  } catch (_) {
    stores.dispose();
    rethrow;
  }
  return (stores: stores, dispose: stores.dispose);
}
