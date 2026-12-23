import 'package:logging/logging.dart';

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
