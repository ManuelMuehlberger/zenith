import 'package:logging/logging.dart';

import '../domain/stores.dart';
import '../services/export_import_service.dart';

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
  Future<BackupResult> save() async {
    try {
      return await _service.exportData()
          ? BackupResult.done
          : BackupResult.cancelled;
    } catch (error, stackTrace) {
      _logger.severe('Failed to save a backup', error, stackTrace);
      return BackupResult.failed;
    }
  }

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
