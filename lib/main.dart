import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app_start.dart';
import 'data/backup_store.dart';
import 'data/real_stores.dart';
import 'dev/debug_data.dart'; // policy: allow-boundary used by debug builds only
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
  await AppStartupService.instance.initializeNotifications();
  await AppStartupService.instance.prepareData();
  final stores = realStores(
    now: now,
    backupService: backupService,
    onReloadFailed: onReadFailed,
    // Release builds drop the whole generator with this condition.
    debug: kDebugMode ? (reload) => DebugData(reload: reload, now: now) : null,
  );
  try {
    await stores.load();
  } catch (_) {
    stores.dispose();
    rethrow;
  }
  return (stores: stores, dispose: stores.dispose);
}
