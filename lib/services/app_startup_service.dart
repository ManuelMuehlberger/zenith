import 'dart:io';

import 'package:logging/logging.dart';

import '../data/exercise_pictures.dart';
import 'backup_pictures.dart';
import 'database_helper.dart';
import 'database_safety.dart';
import 'sync/sync_store.dart';

class AppStartupService {
  static final AppStartupService _instance = AppStartupService();
  static AppStartupService get instance => _instance;

  final Logger _logger = Logger('AppStartupService');

  /// Looks after the stored files before the database is opened: finishes a
  /// restore that was cut off, keeps a copy of good data, cleans pictures of
  /// earlier versions and removes cover pictures nothing shows. Throws only if a
  /// cut off restore cannot be taken back.
  Future<void> prepareData() async {
    final database = DatabaseHelper();
    // A start after a failed read finds it open.
    await database.close();
    final files = DatabaseFiles(await database.databasePath);
    if (await files.hasLeftovers) await files.recover();
    final isGood = await files.protect();
    try {
      final pictures = ExercisePictures();
      await pictures.open();
      final isNew = !await File(files.path).exists();
      final images = isNew
          ? const <String>[]
          : await (await BackupPictures.open()).imagesIn(files.path);
      if (images != null) await pictures.cleanStored(images);
      // An empty or unreadable database says nothing about what is used, and
      // a set aside one can still name pictures.
      if (images != null && isGood && !await File(files.backup).exists()) {
        await pictures.removeUnusedCovers(
          images.toSet(),
          // What another phone deleted can still come back.
          mayRemove: () async => !await SyncStore.isIn(files.path),
        );
      }
    } catch (error, stackTrace) {
      _logger.warning('Failed to clean the pictures', error, stackTrace);
    }
  }
}
