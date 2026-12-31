import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:logging/logging.dart';
import 'package:meta/meta.dart';
import 'package:share_plus/share_plus.dart';
import 'package:sqflite/sqflite.dart';
import 'package:zenith/services/backup_merge.dart';
import 'package:zenith/services/backup_pictures.dart';
import 'package:zenith/services/database_helper.dart';
import 'package:zenith/services/database_safety.dart';
import 'package:zenith/services/exercise_service.dart';
import 'package:zenith/services/exercise_switch_service.dart';
import 'package:zenith/services/picked_backup.dart';
import 'package:zenith/services/sync/sync_store.dart';
import 'package:zenith/services/user_service.dart';
import 'package:zenith/services/workout_service.dart';
import 'package:zenith/services/workout_session_service.dart';
import 'package:zenith/services/workout_template_service.dart';

// policy: allow-public-api test seam for file sharing integration.
typedef ShareFilesCallback =
    Future<ShareResult?> Function(List<XFile> files, {String? subject});
// policy: allow-public-api test seam for picker integration.
typedef PickFileCallback =
    Future<PlatformFile?> Function({required FileType type});

// policy: allow-public-api shown to the user when a picked file is refused.
class BackupRejectedException implements Exception {
  const BackupRejectedException(
    this.message, {
    this.isTooNew = false,
    this.isDamaged = false,
  });

  final String message;
  final bool isTooNew;
  final bool isDamaged;

  @override
  String toString() => message;
}

const String _sqliteHeader = 'SQLite format 3\u0000';

/// The current table names date from this version. Older files cannot be
/// upgraded.
const int _oldestImportableVersion = 3;

/// Tables a backup must contain, keyed by the schema version that added them.
const Map<int, List<String>> _tablesByVersion = {
  3: [
    'Exercise',
    'MuscleGroup',
    'UserData',
    'WeightEntry',
    'Workout',
    'WorkoutExercise',
    'WorkoutFolder',
    'WorkoutSet',
  ],
  4: ['WorkoutTemplate'],
  10: ['WorkoutAchievement'],
  22: ['PlanDraft'],
  24: ['ExerciseSwitch'],
  30: ['Gym', 'GymMachine'],
};

/// `zenith_backup_2026-12-30_14-05.db`, the local time of saving, so that a
/// list of files says which one it is.
String _backupName(DateTime now) {
  final local = now.toLocal().toIso8601String();
  final time = local.substring(11, 16).replaceFirst(':', '-');
  return 'zenith_backup_${local.substring(0, 10)}_$time.db';
}

class ExportImportService {
  static ExportImportService? _instance;
  final Logger _logger = Logger('ExportImportService');
  final DatabaseHelper _databaseHelper;
  final ShareFilesCallback _shareFiles;
  final PickFileCallback _pickFile;
  final Directory Function() _tempDirectoryProvider;
  final DateTime Function() _nowProvider;
  final Future<void> Function() _reloadServices;
  final RestoreStep? _onStep;

  ExportImportService._internal(
    this._databaseHelper, {
    ShareFilesCallback? shareFiles,
    PickFileCallback? pickFile,
    Directory Function()? tempDirectoryProvider,
    DateTime Function()? nowProvider,
    Future<void> Function()? reloadServices,
    RestoreStep? onStep,
  }) : _onStep = onStep,
       _reloadServices = reloadServices ?? _defaultReloadServices,
       _shareFiles = shareFiles ?? _defaultShareFiles,
       _pickFile = pickFile ?? _defaultPickFile,
       _tempDirectoryProvider = tempDirectoryProvider ?? _defaultTempDirectory,
       _nowProvider = nowProvider ?? DateTime.now;

  static ExportImportService get instance {
    _instance ??= ExportImportService._internal(DatabaseHelper());
    return _instance!;
  }

  @visibleForTesting
  factory ExportImportService.withDependencies({
    required DatabaseHelper databaseHelper,
    ShareFilesCallback? shareFiles,
    PickFileCallback? pickFile,
    Directory Function()? tempDirectoryProvider,
    DateTime Function()? nowProvider,
    Future<void> Function()? reloadServices,
    RestoreStep? onStep,
  }) {
    return ExportImportService._internal(
      databaseHelper,
      shareFiles: shareFiles,
      pickFile: pickFile,
      tempDirectoryProvider: tempDirectoryProvider,
      nowProvider: nowProvider,
      reloadServices: reloadServices,
      onStep: onStep,
    );
  }

  static Future<ShareResult?> _defaultShareFiles(
    List<XFile> files, {
    String? subject,
  }) => SharePlus.instance.share(ShareParams(files: files, subject: subject));

  static Future<PlatformFile?> _defaultPickFile({required FileType type}) {
    return FilePicker.pickFile(type: type);
  }

  static Directory _defaultTempDirectory() => Directory.systemTemp;

  static Future<void> _defaultReloadServices() async {
    await WorkoutSessionService.instance.clearActiveSession();
    await ExerciseService.instance.loadExercises();
    await ExerciseSwitchService.instance.load();
    await WorkoutService.instance.loadData();
    await WorkoutTemplateService.instance.loadFolders();
    await UserService.instance.loadUserProfile();
    await WorkoutSessionService.instance.loadActiveSession();
  }

  /// Returns false if the user closed the share sheet without sharing.
  Future<bool> exportData() async {
    _logger.info('Starting database export');
    try {
      // Get the database path
      final dbPath = await _databaseHelper.databasePath;
      final dbFile = File(dbPath);

      if (!await dbFile.exists()) {
        throw Exception('Database file not found at $dbPath');
      }

      final exportPath =
          '${_tempDirectoryProvider().path}/${_backupName(_nowProvider())}';
      final ShareResult? shared;
      try {
        await _copyDatabase(dbFile, exportPath);
        // Only a database has exercises that can name pictures.
        if (await _isDatabase(exportPath)) {
          await SyncStore.dropFrom(exportPath);
          await (await BackupPictures.open()).pack(exportPath);
        }
        shared = await _shareFiles([
          XFile(exportPath),
        ], subject: 'Zenith Workout Tracker Backup');
      } finally {
        await DatabaseFiles.deleteIfExists(exportPath);
      }

      _logger.info('Database export completed');
      return shared?.status != ShareResultStatus.dismissed;
    } catch (e) {
      _logger.severe('Failed to export database: $e');
      rethrow;
    }
  }

  /// Shares the database as it is, for a file that cannot be opened. The file
  /// itself is only read. Pictures are added to the copy if it can be read.
  /// Returns false if the share sheet was closed.
  Future<bool> exportDatabaseFile() async {
    await _databaseHelper.close();
    final dbPath = await _databaseHelper.databasePath;
    if (!await File(dbPath).exists()) {
      throw Exception('Database file not found at $dbPath');
    }
    final folder = await _tempDirectoryProvider().createTemp('zenith_rescue');
    try {
      final name = _backupName(_nowProvider());
      final files = await _rescueCopy(dbPath, '${folder.path}/$name');
      if (files.length == 1) await _addPicturesIfReadable(files.single);
      final shared = await _shareFiles([
        for (final file in files) XFile(file),
      ], subject: 'Zenith Workout Tracker Backup');
      return shared?.status != ShareResultStatus.dismissed;
    } finally {
      await folder.delete(recursive: true);
    }
  }

  /// Leaves [path] as it is if there is no picture or it cannot be written.
  Future<void> _addPicturesIfReadable(String path) async {
    try {
      // Android deletes a damaged file that it opens, so a copy takes that.
      final copy = await File(path).copy('$path.pictures');
      final hadSync = await SyncStore.dropFrom(copy.path);
      final pictures = await BackupPictures.open();
      final count = await pictures.pack(copy.path);
      if (hadSync || count > 0) await copy.rename(path);
    } catch (error, stackTrace) {
      _logger.warning('Saved without pictures', error, stackTrace);
    }
  }

  /// Copies the database to [target] and returns the files to share. Changes
  /// that are still in a `-wal` or `-journal` file are merged into one file, so
  /// that it can be restored. If SQLite cannot do that, the files are shared
  /// as they are.
  Future<List<String>> _rescueCopy(String dbPath, String target) async {
    Future<List<String>> copy() async {
      final copies = [target];
      await File(dbPath).copy(target);
      for (final suffix in ['-wal', '-journal']) {
        final sidecar = File('$dbPath$suffix');
        if (await sidecar.exists() && await sidecar.length() > 0) {
          await sidecar.copy('$target$suffix');
          copies.add('$target$suffix');
        }
      }
      return copies;
    }

    final copies = await copy();
    if (copies.length == 1 || await _mergeSidecars(target)) return [target];
    // The attempt may have changed or removed the copies.
    await DatabaseFiles.deleteSidecars(target);
    return copy();
  }

  /// Works on a copy only: SQLite may delete a damaged file on Android.
  Future<bool> _mergeSidecars(String path) async {
    Database? database;
    try {
      database = await openDatabase(path, singleInstance: false);
      await database.rawQuery('PRAGMA wal_checkpoint(TRUNCATE)');
      // An empty file in place of a deleted one has no tables.
      final tables = await database.rawQuery(
        "SELECT name FROM sqlite_master WHERE name = 'Workout'",
      );
      return tables.isNotEmpty;
    } catch (error, stackTrace) {
      _logger.warning('Could not merge the copy', error, stackTrace);
      return false;
    } finally {
      await database?.close();
    }
  }

  /// Copies the database while it is closed, so that the copy is complete.
  Future<void> _copyDatabase(File database, String path) async {
    await _databaseHelper.close();
    try {
      await database.copy(path);
    } finally {
      await _databaseHelper.database;
    }
  }

  /// Replaces the database with a picked backup and brings its pictures.
  /// Returns false if nothing was picked. On any error the existing data and
  /// pictures stay in place.
  Future<bool> importData() => _logged('import', () async {
    final picked = await _stagePicked();
    if (picked == null) return false;
    await _replace(picked.files);
    return true;
  });

  /// Lets a backup be picked and compares it with the data on the phone.
  /// Nothing is changed. Returns null if nothing was picked.
  Future<PickedBackup?> openBackup() => _logged('comparison', () async {
    final picked = await _stagePicked();
    if (picked == null) return null;
    final savedAt = savedAtOf(picked.name, now: _nowProvider());
    return _compare(picked.files, savedAt);
  });

  /// Like [openBackup], with the backup that [write] makes at a path. A copy of
  /// the data of the phone is there already.
  // policy: allow-public-api an earlier day of the sync is such a backup.
  Future<PickedBackup> openWritten(
    Future<void> Function(String path) write, {
    DateTime? savedAt,
  }) => _logged('comparison with an earlier day', () async {
    final files = await _stage((path) async {
      final db = await _databaseHelper.database;
      await DatabaseFiles.deleteIfExists(path);
      await db.execute('VACUUM INTO ?', [path]);
      await write(path);
    });
    return _compare(files, savedAt);
  });

  Future<PickedBackup> _compare(DatabaseFiles files, DateTime? savedAt) async {
    try {
      return await PickedBackup.compare(
        files,
        helper: _databaseHelper,
        savedAt: savedAt,
        onStep: _onStep,
      );
    } catch (error) {
      await _discard(files);
      if (error is! FormatException) rethrow;
      _logger.warning('The picked backup cannot be read: $error');
      throw const BackupRejectedException(
        'This backup is damaged.',
        isDamaged: true,
      );
    }
  }

  /// Replaces everything with the backup of [openBackup], which is used up.
  Future<void> replaceWithOpened() => _logged('import', () async {
    final files = DatabaseFiles(await _databaseHelper.databasePath);
    // Without the copy a new and empty database would take the place.
    await _verifyBackup(files.staged);
    await _replace(files);
  });

  /// Takes back what [PickedBackup.add] did, see [BackupMerge.takeBack].
  Future<void> takeBack(
    AddedBackup added, {
    Future<void> Function(Iterable<String> ids)? onWeightsGone,
  }) => _logged('undo', () async {
    await BackupMerge(
      database: await _databaseHelper.database,
      files: DatabaseFiles(await _databaseHelper.databasePath),
      onStep: _onStep,
    ).takeBack(added, onWeightsGone: onWeightsGone);
  });

  Future<T> _logged<T>(String what, Future<T> Function() action) async {
    _logger.info('Starting database $what');
    try {
      final result = await action();
      _logger.info('Database $what done');
      return result;
    } catch (e) {
      _logger.severe('Database $what failed: $e');
      rethrow;
    }
  }

  /// Copies a picked file next to the database and checks the copy. Returns
  /// null if nothing was picked.
  Future<({DatabaseFiles files, String name})?> _stagePicked() async {
    // We use FileType.any because on some Android devices/versions,
    // filtering by extension (custom) can prevent selecting files
    // that don't have the exact MIME type registered.
    // However, if the user reports issues, we might need to adjust this.
    final picked = await _pickFile(type: FileType.any);
    if (picked == null) return null;
    final pickedFile = File(picked.path!);
    final files = await _stage(pickedFile.copy);
    return (files: files, name: pickedFile.uri.pathSegments.last);
  }

  /// Lets [write] put a backup next to the database and checks it. All checks
  /// run there and never on a picked file: opening a damaged database can delete
  /// it on Android.
  Future<DatabaseFiles> _stage(Future<void> Function(String path) write) async {
    final files = DatabaseFiles(await _databaseHelper.databasePath);
    // A restore before this one may have been cut off.
    if (await files.hasLeftovers) {
      await _databaseHelper.close();
      await files.recover();
    }
    try {
      // SQLite would apply the journal of an interrupted restore to the copy.
      await DatabaseFiles.deleteSidecars(files.staged);
      await write(files.staged);
      _onStep?.call();
      await _verifyBackup(files.staged);
      // An earlier version left them in. This phone is another one, or was.
      await SyncStore.dropFrom(files.staged);
      return files;
    } catch (_) {
      await _discard(files);
      rethrow;
    }
  }

  /// Makes the copy at [path] the data of the phone again, which stays where it
  /// is. It is one that the app made itself, so its pictures are still here, and
  /// none is deleted.
  // policy: allow-public-api takes a join with a sync back.
  Future<void> goBackTo(String path) => _logged('return', () async {
    final files = await _stage(File(path).copy);
    await _replace(files, keepsPictures: true);
  });

  Future<void> _discard(DatabaseFiles files) async {
    await DatabaseFiles.deleteIfExists(files.staged);
    await DatabaseFiles.deleteSidecars(files.staged);
  }

  Future<void> _replace(
    DatabaseFiles files, {
    bool keepsPictures = false,
  }) async {
    try {
      await _replaceData(
        File(files.staged),
        files,
        keepsPictures: keepsPictures,
      );
    } finally {
      await _discard(files);
    }
    await files.replaceLastGood();
    await _reloadAfterImport();
  }

  /// Puts the verified backup and its pictures in the place of the data. A
  /// marker is there while files change, so that a killed app can take it back.
  Future<void> _replaceData(
    File staged,
    DatabaseFiles files, {
    required bool keepsPictures,
  }) async {
    final pictures = await BackupPictures.open(onStep: _onStep);
    try {
      await pictures.unpack(staged.path);
      final replaced = keepsPictures || await _isSynced(files.path)
          ? null
          : await pictures.imagesIn(files.path);
      // A leftover here would pass for the data this restore replaces.
      await DatabaseFiles.deleteDatabaseAt(files.backup);
      await File(files.marker).create();
      _onStep?.call();
      try {
        // Before the database, so that restored data never lacks them.
        await pictures.place();
        await _replaceDatabase(staged, files);
      } catch (_) {
        await pictures.undo();
        // With something left to bring back, the next start does it.
        if (pictures.isWhole && !await File(files.backup).exists()) {
          await DatabaseFiles.deleteIfExists(files.marker);
        }
        rethrow;
      }
      await pictures.removeReplaced(replaced, files.path);
    } finally {
      await pictures.discard();
    }
  }

  /// Then other phones can still ask for the pictures of this one. The database
  /// can be damaged.
  Future<bool> _isSynced(String path) async {
    try {
      return await File(path).exists() && await SyncStore.isIn(path);
    } on DatabaseException {
      return false;
    }
  }

  Future<bool> _isDatabase(String path) async {
    final reader = await File(path).open();
    final header = await reader.read(_sqliteHeader.length);
    await reader.close();
    return String.fromCharCodes(header) == _sqliteHeader;
  }

  Future<void> _verifyBackup(String path) async {
    if (!await _isDatabase(path)) {
      throw const BackupRejectedException('This file is not a Zenith backup.');
    }

    Database? database;
    try {
      database = await openDatabase(path, singleInstance: false);
      await _verifyContents(database);
    } on DatabaseException catch (e) {
      _logger.warning('Could not read the picked database: $e');
      throw const BackupRejectedException(
        'This backup is damaged.',
        isDamaged: true,
      );
    } finally {
      await database?.close();
    }
  }

  Future<void> _verifyContents(Database database) async {
    final version = await database.getVersion();
    if (version > DatabaseHelper.schemaVersion) {
      throw const BackupRejectedException(
        'This backup is from a newer version of the app. Update the app first.',
        isTooNew: true,
      );
    }

    final rows = await database.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table'",
    );
    final tables = rows.map((row) => row['name']).toSet();
    final hasExpectedTables = _tablesByVersion.entries
        .where((entry) => entry.key <= version)
        .expand((entry) => entry.value)
        .every(tables.contains);
    if (version < _oldestImportableVersion || !hasExpectedTables) {
      throw const BackupRejectedException('This file is not a Zenith backup.');
    }

    final check = await database.rawQuery('PRAGMA quick_check');
    if (check.first.values.first != 'ok') {
      throw const BackupRejectedException(
        'This backup is damaged.',
        isDamaged: true,
      );
    }
  }

  /// Moves [staged] over the live database, restoring the old one if the new
  /// one cannot be opened and upgraded.
  Future<void> _replaceDatabase(File staged, DatabaseFiles files) async {
    final dbPath = files.path;
    final backupPath = files.backup;
    await _databaseHelper.close();
    try {
      final live = File(dbPath);
      final hadDatabase = await live.exists();
      if (hadDatabase) {
        // Under its own name only once it is whole.
        await (await live.copy('$backupPath.part')).rename(backupPath);
        _onStep?.call();
      }

      try {
        // The latest changes of the old database can be in these files.
        await DatabaseFiles.moveSidecars(dbPath, backupPath);
        _onStep?.call();
        await DatabaseFiles.deleteSidecars(dbPath);
        await staged.rename(dbPath);
        _onStep?.call();
        await _databaseHelper.database;
        _onStep?.call();
        await DatabaseFiles.deleteIfExists(files.marker);
        _onStep?.call();
      } catch (e) {
        _logger.severe('Imported database is unusable, restoring: $e');
        await DatabaseFiles.deleteSidecars(dbPath);
        if (hadDatabase) {
          await File(backupPath).rename(dbPath);
          _onStep?.call();
        }
        await DatabaseFiles.moveSidecars(backupPath, dbPath);
        rethrow;
      }
      // Only now is the old copy redundant. After a failed restore it is the
      // only one left, so it stays on disk.
      try {
        await DatabaseFiles.deleteDatabaseAt(backupPath, onStep: _onStep);
        _onStep?.call();
      } catch (e) {
        _logger.warning('Failed to delete the old database: $e');
      }
    } finally {
      // A damaged database that was not replaced cannot be opened, and that
      // must not hide why the restore failed.
      try {
        await _databaseHelper.database;
      } catch (e) {
        _logger.warning('The database cannot be opened: $e');
      }
    }
  }

  Future<void> _reloadAfterImport() async {
    // The data is already in place, so a reload problem is not a failed import.
    try {
      await _reloadServices();
    } catch (e, stackTrace) {
      _logger.severe('Failed to reload after import', e, stackTrace);
    }
  }
}
