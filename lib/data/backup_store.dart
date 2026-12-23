import 'package:logging/logging.dart';

import '../domain/stores.dart';
import '../services/export_import_service.dart';

Future<BackupResult> _saved(
  Future<bool> Function() export,
  Logger logger,
) async {
  try {
    return await export() ? BackupResult.done : BackupResult.cancelled;
  } catch (error, stackTrace) {
    logger.severe('Failed to save a backup', error, stackTrace);
    return BackupResult.failed;
  }
}

/// Saves the database file as it is, for a start that could not read it.
// policy: allow-public-api the backup of the start page.
Future<BackupResult> saveDatabaseFile({ExportImportService? service}) => _saved(
  (service ?? ExportImportService.instance).exportDatabaseFile,
  Logger('StoredBackupStore'),
);

/// Saving and restoring the whole database.
// policy: allow-public-api the BackupStore of the real app.
class StoredBackupStore implements BackupStore {
  StoredBackupStore({required this.reload, ExportImportService? service})
    : _service = service ?? ExportImportService.instance;

  /// Reads all stores again after a restore.
  final Future<void> Function() reload;
  final ExportImportService _service;
  final Logger _logger = Logger('StoredBackupStore');

  @override
  Future<BackupResult> save() => _saved(_service.exportData, _logger);

  @override
  Future<BackupResult> restore() async {
    try {
      if (!await _service.importData()) return BackupResult.cancelled;
    } on BackupRejectedException catch (rejected) {
      if (rejected.isTooNew) return BackupResult.tooNew;
      return rejected.isDamaged ? BackupResult.failed : BackupResult.notABackup;
    } catch (error, stackTrace) {
      _logger.severe('Failed to restore a backup', error, stackTrace);
      return BackupResult.failed;
    }
    // The data is in place, so a reading problem is not a failed restore.
    try {
      await reload();
    } catch (error, stackTrace) {
      _logger.severe('Failed to read the restored data', error, stackTrace);
    }
    return BackupResult.done;
  }
}
