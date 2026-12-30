import 'package:logging/logging.dart';

import '../domain/stores.dart';
import '../services/export_import_service.dart';
import '../services/workout_session_service.dart';
import 'phone_store.dart';

Future<BackupResult> _saved(
  Future<bool> Function() export,
  Future<void> Function()? onSaved,
  Logger logger,
) async {
  try {
    if (!await export()) return BackupResult.cancelled;
    await onSaved?.call();
    return BackupResult.done;
  } catch (error, stackTrace) {
    logger.severe('Failed to save a backup', error, stackTrace);
    return BackupResult.failed;
  }
}

/// Saves the database file as it is, for a start that could not read it.
// policy: allow-public-api the backup of the start page.
Future<BackupResult> saveDatabaseFile({ExportImportService? service}) => _saved(
  (service ?? ExportImportService.instance).exportDatabaseFile,
  () => StoredPhoneStore.writeBackup(DateTime.now()),
  Logger('StoredBackupStore'),
);

/// Restores a backup for a start that could not read the data. The start that
/// follows reads it.
// policy: allow-public-api the restore of the start page.
Future<BackupResult> restoreDatabaseFile({ExportImportService? service}) =>
    _restored(
      service ?? ExportImportService.instance,
      Logger('StoredBackupStore'),
    );

Future<BackupResult> _restored(
  ExportImportService service,
  Logger logger,
) async {
  try {
    return await service.importData()
        ? BackupResult.done
        : BackupResult.cancelled;
  } on BackupRejectedException catch (rejected) {
    if (rejected.isTooNew) return BackupResult.tooNew;
    return rejected.isDamaged ? BackupResult.failed : BackupResult.notABackup;
  } catch (error, stackTrace) {
    logger.severe('Failed to restore a backup', error, stackTrace);
    return BackupResult.failed;
  }
}

/// Saving and restoring the whole database.
// policy: allow-public-api the BackupStore of the real app.
class StoredBackupStore implements BackupStore {
  StoredBackupStore({
    required this.reload,
    this.onSaved,
    ExportImportService? service,
  }) : _service = service ?? ExportImportService.instance;

  /// Reads all stores again after a restore.
  final Future<void> Function() reload;

  /// A backup file was really saved.
  final Future<void> Function()? onSaved;
  final ExportImportService _service;
  final Logger _logger = Logger('StoredBackupStore');

  @override
  Future<BackupResult> save() => _saved(_service.exportData, onSaved, _logger);

  @override
  Future<BackupResult> restore() async {
    if (WorkoutSessionService.instance.hasActiveSession) {
      return BackupResult.running;
    }
    final result = await _restored(_service, _logger);
    if (result != BackupResult.done) return result;
    // The data is in place, so a reading problem is not a failed restore.
    try {
      await reload();
    } catch (error, stackTrace) {
      _logger.severe('Failed to read the restored data', error, stackTrace);
    }
    return result;
  }
}
