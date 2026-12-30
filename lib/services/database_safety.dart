import 'dart:io';

import 'package:logging/logging.dart';
import 'package:sqflite/sqflite.dart';

import 'backup_pictures.dart';

final _logger = Logger('DatabaseSafety');

/// Called between the steps that change files, so that a test can look at what
/// a killed app leaves there.
// policy: allow-public-api test seam of the restore.
typedef RestoreStep = void Function();

// policy: allow-public-api the files of the database, shared with the restore.
enum DatabaseState {
  missing,
  damaged,

  /// Readable, but without a profile.
  empty,
  good,
}

/// The files next to the database at [path].
// policy: allow-public-api shared by the restore and the start of the app.
class DatabaseFiles {
  DatabaseFiles(this.path);

  final String path;

  /// The verified copy of a picked backup, until it takes the place of [path].
  String get staged => '$path.import';

  /// The data a restore replaces, until it is done.
  String get backup => '$path.backup';

  /// Is there while a restore changes files. The restore counts once it is
  /// gone.
  String get marker => '$path.restoring';

  /// The data of the last start that could read it.
  String get lastGood => '$path.good';

  static Future<void> deleteIfExists(String path) async {
    final file = File(path);
    if (await file.exists()) await file.delete();
  }

  static Future<void> deleteSidecars(String path) async {
    for (final suffix in ['-journal', '-wal', '-shm']) {
      await deleteIfExists('$path$suffix');
    }
  }

  /// Moves the changes that are not yet in the file at [from] to [to], never
  /// over changes that are there.
  static Future<void> moveSidecars(String from, String to) async {
    for (final suffix in ['-journal', '-wal']) {
      final file = File('$from$suffix');
      if (await file.exists() && !await File('$to$suffix').exists()) {
        await file.rename('$to$suffix');
      }
    }
  }

  /// The changes beside the file go first: without their file they would not
  /// be seen, and could later be taken for those of another database.
  static Future<void> deleteDatabaseAt(
    String path, {
    RestoreStep? onStep,
  }) async {
    await deleteSidecars(path);
    onStep?.call();
    await deleteIfExists(path);
  }

  /// Checks a copy of the database at [source], as Android deletes a damaged
  /// file that it opens. A good copy is moved to [keepAs]. Never fails, what
  /// cannot be checked counts as damaged.
  Future<DatabaseState> inspect(String source, {String? keepAs}) async {
    final scratch = '$path.check';
    Database? database;
    try {
      final file = File(source);
      if (!await file.exists() || await file.length() == 0) {
        return DatabaseState.missing;
      }
      await _copyWithSidecars(source, scratch);
      database = await openDatabase(scratch, singleInstance: false);
      final check = await database.rawQuery('PRAGMA quick_check');
      if (check.first.values.first != 'ok') return DatabaseState.damaged;
      final profiles = await database.rawQuery(
        'SELECT 1 FROM UserData LIMIT 1',
      );
      await database.close();
      database = null;
      if (profiles.isEmpty) return DatabaseState.empty;
      if (keepAs != null) await File(scratch).rename(keepAs);
      return DatabaseState.good;
    } catch (error, stackTrace) {
      _logger.warning('Could not check the database', error, stackTrace);
      return DatabaseState.damaged;
    } finally {
      await database?.close();
      await deleteIfExists(scratch);
      await deleteSidecars(scratch);
    }
  }

  static Future<void> _copyWithSidecars(String from, String to) async {
    await deleteSidecars(to);
    await File(from).copy(to);
    for (final suffix in ['-journal', '-wal']) {
      final sidecar = File('$from$suffix');
      if (await sidecar.exists()) await sidecar.copy('$to$suffix');
    }
  }

  /// The pictures that the data shows, or null if it cannot be read. A write
  /// that was cut off is only taken back when a file is opened for writing, so
  /// this looks at a copy.
  Future<List<String>?> _shownPictures() async {
    final scratch = '$path.check';
    try {
      await _copyWithSidecars(path, scratch);
      final database = await openDatabase(scratch, singleInstance: false);
      try {
        await database.rawQuery('SELECT count(*) FROM sqlite_master');
      } finally {
        await database.close();
      }
      return await (await BackupPictures.open()).imagesIn(scratch);
    } catch (error, stackTrace) {
      _logger.warning('Could not read the pictures', error, stackTrace);
      return null;
    } finally {
      await deleteIfExists(scratch);
      await deleteSidecars(scratch);
    }
  }

  /// Keeps one copy of data that passed the check. It takes the place of a
  /// database that is gone, as Android deletes a file in which a query meets
  /// damage, or that was started empty afterwards. Returns whether the data
  /// that was there passed the check. Never fails.
  Future<bool> protect() async {
    try {
      final state = await inspect(path, keepAs: lastGood);
      final isGone =
          state == DatabaseState.missing ||
          (state == DatabaseState.empty &&
              await inspect(lastGood) == DatabaseState.good);
      if (!isGone || !await File(lastGood).exists()) {
        return state == DatabaseState.good;
      }
      _logger.severe('The data is gone, using the copy of an earlier start');
      final copy = await File(lastGood).copy('$path.check');
      await deleteSidecars(path);
      await copy.rename(path);
    } catch (error, stackTrace) {
      _logger.severe('Failed to protect the database', error, stackTrace);
    }
    return false;
  }

  /// After a restore the copy of the replaced data must not come back.
  Future<void> replaceLastGood() async {
    try {
      await deleteIfExists(lastGood);
      await inspect(path, keepAs: lastGood);
    } catch (error, stackTrace) {
      _logger.warning('Failed to copy the database', error, stackTrace);
    }
  }

  /// Whether a restore left files behind that [recover] has to look at.
  Future<bool> get hasLeftovers async =>
      await File(marker).exists() ||
      await File(backup).exists() ||
      await File(staged).exists() ||
      await BackupPictures.hasSetAside(File(path).parent.path);

  /// Finishes what a killed restore left behind. A restore that was not done
  /// is taken back. Files of earlier versions, which had no marker, only go
  /// when the data is fine. The database must be closed.
  Future<void> recover({RestoreStep? onStep}) async {
    final isCutOff = await File(marker).exists();
    final hasBackup = await File(backup).exists();
    final hasLive = await File(path).exists();
    final isReplaced = isCutOff && !await File(staged).exists();
    if (hasBackup && (!hasLive || isReplaced)) {
      _logger.warning('Taking a restore back that was not done');
      await deleteSidecars(path);
      onStep?.call();
      await File(backup).rename(path);
      onStep?.call();
    }
    // They may have been moved away before the database was replaced. Without
    // a marker, those of a backup that is gone belong to older data.
    if (isCutOff || !hasLive || (hasBackup && await File(staged).exists())) {
      await moveSidecars(backup, path);
      onStep?.call();
    }
    await BackupPictures.removeUnplaced(File(path).parent.path, _shownPictures);
    onStep?.call();
    await BackupPictures.putBack(
      File(path).parent.path,
      replaceExisting: isCutOff,
    );
    onStep?.call();
    final isSpare =
        isCutOff ||
        !await File(backup).exists() ||
        await inspect(path) == DatabaseState.good;
    if (isSpare) await deleteDatabaseAt(backup, onStep: onStep);
    await deleteIfExists('$backup.part');
    onStep?.call();
    await deleteIfExists(staged);
    await deleteSidecars(staged);
    onStep?.call();
    await deleteIfExists(marker);
  }
}
