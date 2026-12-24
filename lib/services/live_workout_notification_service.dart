import 'dart:async';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:logging/logging.dart';
import 'package:meta/meta.dart';
import 'package:timezone/timezone.dart' as tz;

import '../constants/app_constants.dart';
import '../domain/plan.dart';
import '../domain/profile.dart';
import '../domain/wording.dart';
import '../models/exercise.dart';
import '../models/workout.dart';
import '../models/workout_exercise.dart';
import '../models/workout_set.dart';
import 'user_service.dart';

abstract class NotificationServiceAPI {
  bool get isServiceRunning;

  Future<void> initialize();
  void setNextSetCallback(Function() callback);
  Future<void> startService(
    Workout session,
    int currentExerciseIndex,
    int currentSetIndex,
  );
  Future<void> updateNotification(
    Workout session,
    int currentExerciseIndex,
    int currentSetIndex,
  );
  Future<void> stopService();
  Future<void> restartServiceIfNeeded(
    Workout? session,
    int currentExerciseIndex,
    int currentSetIndex,
  );
}

const String notificationChannelId = 'workout_progress_channel';
const String notificationChannelName = 'Workout Progress';
const String notificationChannelDescription =
    'Notifications for active workout progress';
const int notificationId = 888;
const String appIcon = '@mipmap/ic_launcher';

const int restOverNotificationId = 889;
const String restOverText = 'Rest is over';

/// How long after the end of a rest the system shows the scheduled
/// notification. The app, while it lives, is there first and takes it over.
const Duration restOverGrace = Duration(seconds: 2);

/// Tells a user who left the app that the rest has ended. There is at most one
/// such notification.
// policy: allow-public-api what the session store needs of this service.
abstract class RestNotifications {
  /// Asks whether notifications are allowed, the first time it is called in a
  /// run of the app. The answer changes nothing for the caller.
  Future<void> askPermission();

  /// Lets the system announce the end, also if the app is gone by then.
  Future<void> scheduleRestOver(DateTime endsAt, {required bool vibrate});

  /// Announces the end now, unless the system already did.
  Future<void> showRestOver({required bool vibrate});

  /// Removes the scheduled and the shown notification.
  Future<void> cancelRestOver();
}

// policy: allow-public-api adapter boundary for notification plugin testing.
abstract class LiveWorkoutNotificationsPlugin {
  Future<bool?> initialize(
    InitializationSettings initializationSettings, {
    DidReceiveNotificationResponseCallback? onDidReceiveNotificationResponse,
    DidReceiveBackgroundNotificationResponseCallback?
    onDidReceiveBackgroundNotificationResponse,
  });

  Future<void> createNotificationChannel(
    AndroidNotificationChannel notificationChannel,
  );

  Future<bool?> requestNotificationsPermission();

  Future<void> show(
    int id,
    String? title,
    String? body,
    NotificationDetails? notificationDetails, {
    String? payload,
  });

  Future<void> cancel(int id, {String? tag});

  /// Shows a notification at [scheduledDate], without exact alarms.
  Future<void> schedule(
    int id,
    String title,
    tz.TZDateTime scheduledDate,
    NotificationDetails notificationDetails, {
    String? payload,
  });

  /// The ids of the scheduled notifications that were not shown yet.
  Future<List<int>> pendingIds();
}

// policy: allow-public-api production adapter behind the plugin boundary.
class FlutterLocalNotificationsPluginAdapter
    implements LiveWorkoutNotificationsPlugin {
  FlutterLocalNotificationsPluginAdapter({
    FlutterLocalNotificationsPlugin? flutterLocalNotificationsPlugin,
  }) : _flutterLocalNotificationsPlugin =
           flutterLocalNotificationsPlugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _flutterLocalNotificationsPlugin;

  @override
  Future<bool?> initialize(
    InitializationSettings initializationSettings, {
    DidReceiveNotificationResponseCallback? onDidReceiveNotificationResponse,
    DidReceiveBackgroundNotificationResponseCallback?
    onDidReceiveBackgroundNotificationResponse,
  }) {
    return _flutterLocalNotificationsPlugin.initialize(
      settings: initializationSettings,
      onDidReceiveNotificationResponse: onDidReceiveNotificationResponse,
      onDidReceiveBackgroundNotificationResponse:
          onDidReceiveBackgroundNotificationResponse,
    );
  }

  @override
  Future<void> createNotificationChannel(
    AndroidNotificationChannel notificationChannel,
  ) async {
    await _flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(notificationChannel);
  }

  @override
  Future<bool?> requestNotificationsPermission() async {
    final androidPlugin = _flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (androidPlugin != null) {
      return androidPlugin.requestNotificationsPermission();
    }
    final iosPlugin = _flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    if (iosPlugin != null) {
      return iosPlugin.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
    }
    return true;
  }

  @override
  Future<void> show(
    int id,
    String? title,
    String? body,
    NotificationDetails? notificationDetails, {
    String? payload,
  }) {
    return _flutterLocalNotificationsPlugin.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: notificationDetails,
      payload: payload,
    );
  }

  @override
  Future<void> cancel(int id, {String? tag}) {
    return _flutterLocalNotificationsPlugin.cancel(id: id, tag: tag);
  }

  @override
  Future<void> schedule(
    int id,
    String title,
    tz.TZDateTime scheduledDate,
    NotificationDetails notificationDetails, {
    String? payload,
  }) {
    return _flutterLocalNotificationsPlugin.zonedSchedule(
      id: id,
      title: title,
      scheduledDate: scheduledDate,
      notificationDetails: notificationDetails,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      payload: payload,
    );
  }

  @override
  Future<List<int>> pendingIds() async => [
    for (final request
        in await _flutterLocalNotificationsPlugin.pendingNotificationRequests())
      request.id,
  ];
}

// policy: allow-public-api production notification service.
class LiveWorkoutNotificationService
    implements NotificationServiceAPI, RestNotifications {
  final LiveWorkoutNotificationsPlugin _notificationsPlugin;
  final Logger _logger;

  static final LiveWorkoutNotificationService _instance =
      LiveWorkoutNotificationService._internal();
  factory LiveWorkoutNotificationService() => _instance;
  LiveWorkoutNotificationService._internal()
    : _notificationsPlugin = FlutterLocalNotificationsPluginAdapter(),
      _logger = Logger('LiveWorkoutNotificationService');

  @visibleForTesting
  LiveWorkoutNotificationService.withDependencies({
    LiveWorkoutNotificationsPlugin? notificationsPlugin,
    Logger? logger,
  }) : _notificationsPlugin =
           notificationsPlugin ?? FlutterLocalNotificationsPluginAdapter(),
       _logger = logger ?? Logger('LiveWorkoutNotificationService');

  bool _isServiceRunning = false;
  Timer? _updateTimer;
  Workout? _currentSession;
  int _currentExerciseIndex = 0;
  int _currentSetIndex = 0;
  DateTime? _sessionStartTime;

  bool _askedPermission = false;

  // Callback for handling notification actions
  Function()? _onNextSetCallback;

  @override
  bool get isServiceRunning => _isServiceRunning;

  @override
  Future<void> initialize() async {
    _logger.info('Initializing notification service');
    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings(appIcon);

    // Nothing is asked at the start, see [askPermission].
    const DarwinInitializationSettings initializationSettingsIOS =
        DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        );

    const InitializationSettings initializationSettings =
        InitializationSettings(
          android: initializationSettingsAndroid,
          iOS: initializationSettingsIOS,
        );

    await _notificationsPlugin.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse:
          (NotificationResponse notificationResponse) async {
            _logger.info(
              'Notification action received: ${notificationResponse.actionId}',
            );

            if (notificationResponse.actionId == 'next_set') {
              _logger.info('Next set action triggered from notification');
              _onNextSetCallback?.call();
            }
          },
    );

    // Create Android notification channel
    const AndroidNotificationChannel channel = AndroidNotificationChannel(
      notificationChannelId,
      notificationChannelName,
      description: notificationChannelDescription,
      importance: Importance.low,
      showBadge: false,
      enableVibration: false,
      playSound: false,
    );

    await _notificationsPlugin.createNotificationChannel(channel);
    _logger.info('Notification service initialized');
  }

  @override
  void setNextSetCallback(Function() callback) {
    _logger.fine('Setting next set callback');
    _onNextSetCallback = callback;
  }

  @override
  Future<void> startService(
    Workout session,
    int currentExerciseIndex,
    int currentSetIndex,
  ) async {
    _logger.info('Starting notification service for session: ${session.id}');
    // It runs also without the permission: the system then drops what is shown,
    // and the next refresh appears once it is given.
    _isServiceRunning = true;
    _currentSession = session;
    _currentExerciseIndex = currentExerciseIndex;
    _currentSetIndex = currentSetIndex;
    _sessionStartTime = session.startedAt ?? DateTime.now();

    _startPeriodicUpdates();

    await _showNotification();
    _logger.info('Notification service started successfully');
  }

  void _startPeriodicUpdates() {
    _updateTimer?.cancel();
    _updateTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_currentSession != null && _isServiceRunning) {
        unawaited(
          _showNotification().catchError((Object error) {
            _logger.warning('Failed to refresh the notification: $error');
          }),
        );
      }
    });
  }

  @override
  Future<void> updateNotification(
    Workout session,
    int currentExerciseIndex,
    int currentSetIndex,
  ) async {
    _logger.fine('Updating notification for session: ${session.id}');
    if (!_isServiceRunning) {
      _logger.warning('Service not running, starting it now');
      await startService(session, currentExerciseIndex, currentSetIndex);
      return;
    }

    _currentSession = session;
    _currentExerciseIndex = currentExerciseIndex;
    _currentSetIndex = currentSetIndex;

    await _showNotification();
    _logger.fine('Notification updated successfully');
  }

  @override
  Future<void> stopService() async {
    _logger.info('Stopping notification service');
    if (!_isServiceRunning) {
      _logger.info('Service was not running');
      return;
    }

    _updateTimer?.cancel();
    _updateTimer = null;
    _isServiceRunning = false;
    _currentSession = null;
    _sessionStartTime = null;

    await _notificationsPlugin.cancel(notificationId);
    _logger.info('Notification service stopped');
  }

  @override
  Future<void> askPermission() async {
    if (_askedPermission) return;
    _askedPermission = true;
    final granted = await _notificationsPlugin.requestNotificationsPermission();
    if (granted != true) _logger.info('Notifications are not allowed');
  }

  bool _isRestOverScheduled = false;

  @override
  Future<void> scheduleRestOver(
    DateTime endsAt, {
    required bool vibrate,
  }) async {
    await cancelRestOver();
    // An absolute time in UTC needs no time zone database.
    await _notificationsPlugin.schedule(
      restOverNotificationId,
      restOverText,
      tz.TZDateTime.from(endsAt.toUtc().add(restOverGrace), tz.UTC),
      _restOverDetails(vibrate),
      payload: 'active_workout_screen',
    );
    _isRestOverScheduled = true;
  }

  @override
  Future<void> showRestOver({required bool vibrate}) async {
    // A scheduled one that is not pending anymore was shown by the system.
    if (_isRestOverScheduled &&
        !(await _notificationsPlugin.pendingIds()).contains(
          restOverNotificationId,
        )) {
      return;
    }
    await cancelRestOver();
    await _notificationsPlugin.show(
      restOverNotificationId,
      restOverText,
      null,
      _restOverDetails(vibrate),
      payload: 'active_workout_screen',
    );
  }

  @override
  Future<void> cancelRestOver() async {
    _isRestOverScheduled = false;
    await _notificationsPlugin.cancel(restOverNotificationId);
  }

  /// A channel keeps its vibration setting on Android, so there are two. iOS
  /// shows nothing while the app is in front.
  NotificationDetails _restOverDetails(bool vibrate) => NotificationDetails(
    android: AndroidNotificationDetails(
      vibrate ? 'rest_over_channel' : 'rest_over_silent_channel',
      vibrate ? restOverText : '$restOverText, silent',
      channelDescription: 'Says when the rest between sets has ended',
      icon: appIcon,
      importance: Importance.high,
      priority: Priority.high,
      playSound: false,
      enableVibration: vibrate,
      category: AndroidNotificationCategory.workout,
    ),
    iOS: DarwinNotificationDetails(
      presentAlert: false,
      presentBanner: false,
      presentList: false,
      presentSound: vibrate,
    ),
  );

  @override
  Future<void> restartServiceIfNeeded(
    Workout? session,
    int currentExerciseIndex,
    int currentSetIndex,
  ) async {
    if (session != null &&
        session.status == WorkoutStatus.inProgress &&
        !_isServiceRunning) {
      _logger.info(
        'Restarting notification service for active session: ${session.id}',
      );
      await startService(session, currentExerciseIndex, currentSetIndex);
    }
  }

  Future<void> _showNotification() async {
    if (_currentSession == null) {
      _logger.finer('No current session, skipping notification update');
      return;
    }

    final sessionData = _formatSessionData(
      _currentSession!,
      _currentExerciseIndex,
      _currentSetIndex,
    );
    _logger.finest('Showing notification with data: $sessionData');

    final String title = sessionData['title'] ?? 'Active Workout';
    final String body = sessionData['body'] ?? 'Tracking progress...';
    final String subText = sessionData['subText'] ?? '';
    final String elapsedTime = sessionData['elapsedTime'] ?? '00:00';
    final int completedSets = sessionData['completedSets'] ?? 0;
    final int totalSets = sessionData['totalSets'] ?? 0;
    final int progressValue = sessionData['progressValue'] ?? 0;
    //final bool canAdvanceSet = sessionData['canAdvanceSet'] ?? false;

    // Create notification actions
    const List<AndroidNotificationAction> actions =
        <AndroidNotificationAction>[];

    await _notificationsPlugin.show(
      notificationId,
      '$title | $elapsedTime',
      '$body${subText.isNotEmpty ? ' | $subText' : ''}',
      NotificationDetails(
        android: AndroidNotificationDetails(
          notificationChannelId,
          notificationChannelName,
          channelDescription: notificationChannelDescription,
          icon: appIcon,
          ongoing: true,
          autoCancel: false,
          playSound: false,
          enableVibration: false,
          priority: Priority.low,
          importance: Importance.low,
          showProgress: true,
          maxProgress: 100,
          progress: progressValue,
          ticker: 'Workout Progress Update',
          subText: totalSets > 0
              ? '$completedSets of $totalSets sets done'
              : null,
          actions: actions,
          category: AndroidNotificationCategory.workout,
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: false,
          presentBadge: false,
          presentSound: false,
          subtitle: subText.isNotEmpty ? subText : null,
          threadIdentifier: 'workout_progress',
        ),
      ),
      payload: 'active_workout_screen',
    );
  }

  String _formatGoal(
    WorkoutSet set, {
    required bool isCardio,
    required double? plannedWeight,
  }) {
    if (isCardio) {
      final seconds = set.targetDurationSeconds ?? 0;
      return seconds == 0
          ? ''
          : setText(
              SetEntry.cardio(seconds: seconds, level: 0),
              _weightUnit,
              planned: true,
            );
    }
    final reps = set.targetReps ?? 0;
    final weight = plannedWeight ?? 0;
    if (reps == 0) {
      return weight > 0 ? weightText(weight, _weightUnit) : '';
    }
    return setText(SetEntry.strength(reps: reps, kg: weight), _weightUnit);
  }

  WeightUnit get _weightUnit => UserService.instance.units == Units.imperial
      ? WeightUnit.lb
      : WeightUnit.kg;

  Map<String, dynamic> _formatSessionData(
    Workout session,
    int currentExerciseIndex,
    int currentSetIndex,
  ) {
    String currentExerciseName = "Workout Starting...";
    String nextExerciseName = "";
    String progressDetails = "";
    String setProgress = "";
    final int totalWorkoutExercises = session.exercises.length;
    int currentWorkoutExerciseNum = currentExerciseIndex + 1;

    // Use the same progress calculation as the active workout screen
    int completedSets = 0;
    int totalSets = 0;

    // Calculate completed and total sets
    for (final exercise in session.exercises) {
      totalSets += exercise.sets.length;
      completedSets += exercise.sets.where((set) => set.isCompleted).length;
    }

    if (totalWorkoutExercises > 0 &&
        currentExerciseIndex < totalWorkoutExercises) {
      final WorkoutExercise currentWorkoutExercise =
          session.exercises[currentExerciseIndex];
      // Use exerciseDetail, ensure it's loaded or provide fallback
      currentExerciseName =
          currentWorkoutExercise.exerciseDetail?.name ??
          currentWorkoutExercise.exerciseSlug;

      if (currentWorkoutExercise.sets.isNotEmpty &&
          currentSetIndex < currentWorkoutExercise.sets.length) {
        final WorkoutSet currentWorkoutSet =
            currentWorkoutExercise.sets[currentSetIndex];
        final int currentSetNum = currentSetIndex + 1;
        final int totalSetsForExercise = currentWorkoutExercise.sets.length;

        setProgress = currentWorkoutExercise.sets.every((s) => s.isCompleted)
            ? 'All sets done'
            : 'Set $currentSetNum of $totalSetsForExercise';

        progressDetails = _formatGoal(
          currentWorkoutSet,
          plannedWeight: currentWorkoutExercise.plannedWeightOf(
            currentSetIndex,
          ),
          isCardio:
              currentWorkoutExercise.exerciseDetail?.type ==
              ExerciseType.cardio,
        );
      } else if (currentWorkoutExercise.sets.isEmpty) {
        progressDetails = "No sets configured";
        setProgress =
            "Exercise $currentWorkoutExerciseNum of $totalWorkoutExercises";
      } else {
        progressDetails = "Moving to next exercise...";
        setProgress =
            "Exercise $currentWorkoutExerciseNum of $totalWorkoutExercises";
      }

      if (currentExerciseIndex + 1 < totalWorkoutExercises) {
        final nextWorkoutExercise = session.exercises[currentExerciseIndex + 1];
        // Use exerciseDetail, ensure it's loaded or provide fallback
        nextExerciseName =
            "Next: ${nextWorkoutExercise.exerciseDetail?.name ?? nextWorkoutExercise.exerciseSlug}";
      } else {
        nextExerciseName = "Final exercise!";
      }
    } else if (currentExerciseIndex >= totalWorkoutExercises &&
        totalWorkoutExercises > 0) {
      currentExerciseName = "Workout Complete!";
      nextExerciseName = "Tap to finish";
      progressDetails = "Great job!";
      setProgress = "All exercises completed";
      currentWorkoutExerciseNum = totalWorkoutExercises;
      completedSets = totalSets;
    } else {
      currentExerciseName = "No exercises in workout";
      nextExerciseName = "";
      progressDetails = "";
      setProgress = "";
    }

    final Duration elapsedTime = DateTime.now().difference(
      _sessionStartTime ?? (session.startedAt ?? DateTime.now()),
    );
    final String elapsedTimeStr =
        "${elapsedTime.inMinutes.toString().padLeft(2, '0')}:${(elapsedTime.inSeconds % 60).toString().padLeft(2, '0')}";

    // Calculate progress percentage
    double progressValue = 0;
    if (totalSets > 0) {
      progressValue = (completedSets / totalSets) * 100;
      if (progressValue > 100) progressValue = 100;
    }

    return {
      'title': currentExerciseName,
      'body': [
        setProgress,
        progressDetails,
      ].where((part) => part.isNotEmpty).join(', '),
      'subText': nextExerciseName,
      'elapsedTime': elapsedTimeStr,
      'totalExercises': totalWorkoutExercises,
      'currentExerciseNum': currentWorkoutExerciseNum,
      'completedSets': completedSets,
      'totalSets': totalSets,
      'progressValue': progressValue.toInt(),
      'canAdvanceSet':
          currentExerciseIndex < totalWorkoutExercises &&
          currentSetIndex <
              (totalWorkoutExercises > 0
                  ? session.exercises[currentExerciseIndex].sets.length
                  : 0),
    };
  }
}
