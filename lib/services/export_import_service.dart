import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:logging/logging.dart';
import 'package:meta/meta.dart';
import 'package:share_plus/share_plus.dart';
import 'package:sqflite/sqflite.dart';
import 'package:zenith/services/database_helper.dart';
import 'package:zenith/services/exercise_service.dart';
import 'package:zenith/services/insights/insight_feed_service.dart';
import 'package:zenith/services/insights_service.dart';
import 'package:zenith/services/user_service.dart';
import 'package:zenith/services/workout_service.dart';
import 'package:zenith/services/workout_session_service.dart';
import 'package:zenith/services/workout_template_service.dart';

// policy: allow-public-api test seam for file sharing integration.
typedef ShareFilesCallback =
    Future<void> Function(List<XFile> files, {String? subject});
// policy: allow-public-api test seam for picker integration.
typedef PickFilesCallback =
    Future<FilePickerResult?> Function({
      required FileType type,
      required bool allowMultiple,
    });

// policy: allow-public-api shown to the user when a picked file is refused.
class BackupRejectedException implements Exception {
  const BackupRejectedException(this.message);

  final String message;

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
};

class ExportImportService {
  static ExportImportService? _instance;
  final Logger _logger = Logger('ExportImportService');
  final DatabaseHelper _databaseHelper;
  final ShareFilesCallback _shareFiles;
  final PickFilesCallback _pickFiles;
  final Directory Function() _tempDirectoryProvider;
  final DateTime Function() _nowProvider;
  final Future<void> Function() _reloadServices;

  ExportImportService._internal(
    this._databaseHelper, {
    ShareFilesCallback? shareFiles,
    PickFilesCallback? pickFiles,
    Directory Function()? tempDirectoryProvider,
    DateTime Function()? nowProvider,
    Future<void> Function()? reloadServices,
  }) : _reloadServices = reloadServices ?? _defaultReloadServices,
       _shareFiles = shareFiles ?? _defaultShareFiles,
       _pickFiles = pickFiles ?? _defaultPickFiles,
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
    PickFilesCallback? pickFiles,
    Directory Function()? tempDirectoryProvider,
    DateTime Function()? nowProvider,
    Future<void> Function()? reloadServices,
  }) {
    return ExportImportService._internal(
      databaseHelper,
      shareFiles: shareFiles,
      pickFiles: pickFiles,
      tempDirectoryProvider: tempDirectoryProvider,
      nowProvider: nowProvider,
      reloadServices: reloadServices,
    );
  }

  static Future<void> _defaultShareFiles(
    List<XFile> files, {
    String? subject,
  }) async {
    await SharePlus.instance.share(ShareParams(files: files, subject: subject));
  }

  static Future<FilePickerResult?> _defaultPickFiles({
    required FileType type,
    required bool allowMultiple,
  }) {
    return FilePicker.pickFiles(type: type, allowMultiple: allowMultiple);
  }

  static Directory _defaultTempDirectory() => Directory.systemTemp;

  static Future<void> _defaultReloadServices() async {
    await InsightsService.instance.clearCache();
    await InsightFeedService.instance.invalidateCache();
    await WorkoutSessionService.instance.clearActiveSession();
    await ExerciseService.instance.loadExercises();
    await WorkoutService.instance.loadData();
    await WorkoutTemplateService.instance.loadFolders();
    await UserService.instance.loadUserProfile();
    await WorkoutSessionService.instance.loadActiveSession();
  }

  Future<void> exportData() async {
    _logger.info('Starting database export');
    try {
      // Get the database path
      final dbPath = await _databaseHelper.databasePath;
      final dbFile = File(dbPath);

      if (!await dbFile.exists()) {
        throw Exception('Database file not found at $dbPath');
      }

      // Close the database to ensure all data is flushed and file is safe to copy
      await _databaseHelper.close();

      try {
        // Share the database file directly
        // We use the original file path. SharePlus copies it internally usually.
        // If we wanted to be extra safe we could copy to a temp dir first,
        // but closing the DB should be enough.

        final timestamp = _nowProvider().millisecondsSinceEpoch;
        final exportName = 'zenith_backup_$timestamp.db';

        // Create a temporary copy with the timestamped name for sharing
        final tempDir = _tempDirectoryProvider();
        final tempFile = await dbFile.copy('${tempDir.path}/$exportName');

        await _shareFiles([
          XFile(tempFile.path),
        ], subject: 'Zenith Workout Tracker Backup');

        // Clean up temp file
        if (await tempFile.exists()) {
          await tempFile.delete();
        }
      } finally {
        // Re-open the database (accessing the property triggers init)
        await _databaseHelper.database;
      }

      _logger.info('Database export completed');
    } catch (e) {
      _logger.severe('Failed to export database: $e');
      // Ensure database is re-opened even if export fails
      try {
        await _databaseHelper.database;
      } catch (dbError) {
        _logger.severe(
          'Failed to re-open database after export error: $dbError',
        );
      }
      rethrow;
    }
  }

  /// Replaces the database with a picked backup. Returns false if nothing was
  /// picked. On any error the existing data stays in place.
  Future<bool> importData() async {
    _logger.info('Starting database import');
    try {
      final result = await _pickFiles(
        type: FileType.any,
        // We use FileType.any because on some Android devices/versions,
        // filtering by extension (custom) can prevent selecting files
        // that don't have the exact MIME type registered.
        // However, if the user reports issues, we might need to adjust this.
        allowMultiple: false,
      );

      if (result == null || result.files.isEmpty) {
        _logger.info('No file selected for import');
        return false;
      }

      final pickedFile = File(result.files.single.path!);
      final dbPath = await _databaseHelper.databasePath;
      // All checks run on a copy next to the database, never on the picked
      // file: opening a damaged database can delete it on Android.
      final staged = File('$dbPath.import');
      try {
        await pickedFile.copy(staged.path);
        await _verifyBackup(staged.path);
        await _replaceDatabase(staged, dbPath);
      } finally {
        await _deleteIfExists(staged.path);
      }

      await _reloadAfterImport();
      _logger.info('Database import completed successfully');
      return true;
    } catch (e) {
      _logger.severe('Failed to import database: $e');
      rethrow;
    }
  }

  Future<void> _verifyBackup(String path) async {
    final reader = await File(path).open();
    final header = await reader.read(_sqliteHeader.length);
    await reader.close();
    if (String.fromCharCodes(header) != _sqliteHeader) {
      throw const BackupRejectedException('This file is not a Zenith backup.');
    }

    Database? database;
    try {
      database = await openDatabase(path, singleInstance: false);
      await _verifyContents(database);
    } on DatabaseException catch (e) {
      _logger.warning('Could not read the picked database: $e');
      throw const BackupRejectedException('This backup is damaged.');
    } finally {
      await database?.close();
    }
  }

  Future<void> _verifyContents(Database database) async {
    final version = await database.getVersion();
    if (version > DatabaseHelper.schemaVersion) {
      throw const BackupRejectedException(
        'This backup is from a newer version of the app. Update the app first.',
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
      throw const BackupRejectedException('This backup is damaged.');
    }
  }

  /// Moves [staged] over the live database, restoring the old one if the new
  /// one cannot be opened and upgraded.
  Future<void> _replaceDatabase(File staged, String dbPath) async {
    final backupPath = '$dbPath.backup';
    await _databaseHelper.close();
    try {
      final live = File(dbPath);
      final hadDatabase = await live.exists();
      if (hadDatabase) {
        await live.copy(backupPath);
      }

      try {
        await _deleteSidecars(dbPath);
        await staged.rename(dbPath);
        await _databaseHelper.database;
      } catch (e) {
        _logger.severe('Imported database is unusable, restoring: $e');
        await _deleteSidecars(dbPath);
        if (hadDatabase) {
          await File(backupPath).rename(dbPath);
        }
        rethrow;
      }
      // Only now is the old copy redundant. After a failed restore it is the
      // only one left, so it stays on disk.
      await _deleteIfExists(backupPath);
    } finally {
      await _databaseHelper.database;
    }
  }

  Future<void> _deleteSidecars(String dbPath) async {
    for (final suffix in ['-journal', '-wal', '-shm']) {
      await _deleteIfExists('$dbPath$suffix');
    }
  }

  Future<void> _deleteIfExists(String path) async {
    final file = File(path);
    if (await file.exists()) {
      await file.delete();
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
