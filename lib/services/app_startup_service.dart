import 'dart:io';

import 'package:logging/logging.dart';

import '../data/exercise_pictures.dart';
import 'backup_pictures.dart';
import 'database_helper.dart';
import 'database_safety.dart';
import 'live_workout_notification_service.dart';
import 'workout_session_service.dart';

class AppStartupService {
  AppStartupService({
    Future<void> Function()? initializeNotifications,
    void Function()? initializeNotificationCallback,
  }) : _initializeNotifications =
           initializeNotifications ??
           (() => LiveWorkoutNotificationService().initialize()),
       _initializeNotificationCallback =
           initializeNotificationCallback ??
           WorkoutSessionService.instance.initializeNotificationCallback;

  static final AppStartupService _instance = AppStartupService();
  static AppStartupService get instance => _instance;

  final Logger _logger = Logger('AppStartupService');
  final Future<void> Function() _initializeNotifications;
  final void Function() _initializeNotificationCallback;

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
        await pictures.removeUnusedCovers(images.toSet());
      }
    } catch (error, stackTrace) {
      _logger.warning('Failed to clean the pictures', error, stackTrace);
    }
  }

  /// What the start needs before any data is read. Never fails.
  Future<void> initializeNotifications() async {
    try {
      await _initializeNotifications();
    } catch (error, stackTrace) {
      // Workouts can be logged without notifications.
      _logger.severe('Notifications are unavailable', error, stackTrace);
    }
    _initializeNotificationCallback();
  }
}
