import 'package:logging/logging.dart';

import '../domain/backup_contents.dart';
import '../domain/stores.dart';
import '../services/backup_merge.dart';
import '../services/export_import_service.dart';
import '../services/picked_backup.dart';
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
  } catch (error, stackTrace) {
    return _refused(error, stackTrace, logger);
  }
}

BackupResult _refused(Object error, StackTrace stackTrace, Logger logger) {
  if (error is BackupRejectedException) {
    if (error.isTooNew) return BackupResult.tooNew;
    return error.isDamaged ? BackupResult.failed : BackupResult.notABackup;
  }
  logger.severe('Failed to restore a backup', error, stackTrace);
  return BackupResult.failed;
}

/// Saving and restoring the whole database, and adding a backup to it.
// policy: allow-public-api the BackupStore of the real app.
class StoredBackupStore implements BackupStore {
  StoredBackupStore({
    required this.reload,
    required this.reloadAdded,
    this.onSaved,
    this.onWeightsGone,
    ExportImportService? service,
  }) : _service = service ?? ExportImportService.instance;

  /// Reads all stores again after a restore.
  final Future<void> Function() reload;

  /// Reads what adding a backup can change. The running workout goes on as it
  /// is.
  final Future<void> Function() reloadAdded;

  /// A backup file was really saved.
  final Future<void> Function()? onSaved;

  /// Hears of the body weights that are deleted when adding is taken back.
  final Future<void> Function(Iterable<String> ids)? onWeightsGone;
  final ExportImportService _service;
  final Logger _logger = Logger('StoredBackupStore');

  @override
  Future<BackupResult> save() => _saved(_service.exportData, onSaved, _logger);

  @override
  Future<BackupResult> restore() =>
      _replaced(() => _restored(_service, _logger));

  Future<BackupResult> _replaced(Future<BackupResult> Function() action) async {
    if (WorkoutSessionService.instance.hasActiveSession) {
      return BackupResult.running;
    }
    final result = await action();
    if (result == BackupResult.done) await _read(reload);
    return result;
  }

  /// The data is in place, so a reading problem is not a failed restore.
  Future<void> _read(Future<void> Function() reload) async {
    try {
      await reload();
    } catch (error, stackTrace) {
      _logger.severe('Failed to read the restored data', error, stackTrace);
    }
  }

  @override
  Future<({BackupResult result, OpenBackup? backup})> open() async {
    try {
      final picked = await _service.openBackup();
      return picked == null
          ? (result: BackupResult.cancelled, backup: null)
          : (result: BackupResult.done, backup: _Opened(this, picked));
    } catch (error, stackTrace) {
      return (result: _refused(error, stackTrace, _logger), backup: null);
    }
  }
}

class _Opened implements OpenBackup {
  _Opened(this._store, this._picked);
  final StoredBackupStore _store;
  final PickedBackup _picked;

  @override
  BackupContents get contents => _picked.contents;

  @override
  Future<Undo?> add() async {
    final AddedBackup added;
    try {
      added = await _picked.add();
    } on PhoneChangedException {
      return null;
    }
    await _store._read(_store.reloadAdded);
    return () async {
      await _store._service.takeBack(
        added,
        onWeightsGone: _store.onWeightsGone,
      );
      await _store._read(_store.reloadAdded);
    };
  }

  @override
  Future<BackupResult> replace() => _store._replaced(() async {
    try {
      await _store._service.replaceWithOpened();
      return BackupResult.done;
    } catch (error, stackTrace) {
      return _refused(error, stackTrace, _store._logger);
    }
  });

  @override
  Future<void> close() => _picked.close();
}
