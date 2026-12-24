import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:zenith/constants/app_constants.dart';
import 'package:zenith/models/exercise.dart';
import 'package:zenith/models/muscle_group.dart';
import 'package:zenith/models/user_data.dart';
import 'package:zenith/models/workout.dart';
import 'package:zenith/models/workout_exercise.dart';
import 'package:zenith/models/workout_set.dart';
import 'package:zenith/services/live_workout_notification_service.dart';
import 'package:zenith/services/user_service.dart';

class TestNotificationsPlugin implements LiveWorkoutNotificationsPlugin {
  InitializationSettings? initializationSettings;
  DidReceiveNotificationResponseCallback? onDidReceiveNotificationResponse;
  final List<TestShownNotification> shownNotifications =
      <TestShownNotification>[];
  final List<int> cancelledNotificationIds = <int>[];
  final List<AndroidNotificationChannel> createdChannels =
      <AndroidNotificationChannel>[];
  bool? permissionGranted = true;
  int requestPermissionCallCount = 0;

  /// Scheduled and not shown yet, by id.
  final Map<int, TestShownNotification> pending = {};
  final Map<int, DateTime> dueAt = {};

  @override
  Future<void> schedule(
    int id,
    String title,
    tz.TZDateTime scheduledDate,
    NotificationDetails notificationDetails, {
    String? payload,
  }) async {
    dueAt[id] = scheduledDate;
    pending[id] = TestShownNotification(
      id: id,
      title: title,
      body: null,
      notificationDetails: notificationDetails,
      payload: payload,
    );
  }

  @override
  Future<List<int>> pendingIds() async => pending.keys.toList();

  /// What the system does when a scheduled notification is due.
  void deliver(int id) => shownNotifications.add(pending.remove(id)!);

  @override
  Future<bool?> initialize(
    InitializationSettings initializationSettings, {
    DidReceiveNotificationResponseCallback? onDidReceiveNotificationResponse,
    DidReceiveBackgroundNotificationResponseCallback?
    onDidReceiveBackgroundNotificationResponse,
  }) async {
    this.initializationSettings = initializationSettings;
    this.onDidReceiveNotificationResponse = onDidReceiveNotificationResponse;
    return true;
  }

  @override
  Future<void> createNotificationChannel(
    AndroidNotificationChannel notificationChannel,
  ) async {
    createdChannels.add(notificationChannel);
  }

  @override
  Future<void> show(
    int id,
    String? title,
    String? body,
    NotificationDetails? notificationDetails, {
    String? payload,
  }) async {
    shownNotifications.add(
      TestShownNotification(
        id: id,
        title: title,
        body: body,
        notificationDetails: notificationDetails,
        payload: payload,
      ),
    );
  }

  @override
  Future<void> cancel(int id, {String? tag}) async {
    cancelledNotificationIds.add(id);
    pending.remove(id);
  }

  @override
  Future<bool?> requestNotificationsPermission() async {
    requestPermissionCallCount += 1;
    return permissionGranted;
  }
}

class TestShownNotification {
  const TestShownNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.notificationDetails,
    required this.payload,
  });

  final int id;
  final String? title;
  final String? body;
  final NotificationDetails? notificationDetails;
  final String? payload;
}

Workout buildSession({
  WorkoutStatus status = WorkoutStatus.inProgress,
  DateTime? startedAt,
  List<WorkoutExercise>? exercises,
}) {
  const firstExerciseId = 'exercise-1';
  const secondExerciseId = 'exercise-2';

  return Workout(
    id: 'workout-1',
    name: 'Push Day',
    status: status,
    startedAt: startedAt,
    exercises:
        exercises ??
        <WorkoutExercise>[
          WorkoutExercise(
            id: firstExerciseId,
            workoutId: 'workout-1',
            exerciseSlug: 'bench-press',
            orderIndex: 0,
            sets: <WorkoutSet>[
              WorkoutSet(
                id: 'set-1',
                workoutExerciseId: firstExerciseId,
                setIndex: 0,
                targetReps: 10,
                targetWeight: 60,
                isCompleted: true,
              ),
              WorkoutSet(
                id: 'set-2',
                workoutExerciseId: firstExerciseId,
                setIndex: 1,
                targetReps: 8,
                targetWeight: 70,
              ),
            ],
          ),
          WorkoutExercise(
            id: secondExerciseId,
            workoutId: 'workout-1',
            exerciseSlug: 'row',
            orderIndex: 1,
            sets: <WorkoutSet>[
              WorkoutSet(
                id: 'set-3',
                workoutExerciseId: secondExerciseId,
                setIndex: 0,
                targetReps: 12,
              ),
            ],
          ),
        ],
  );
}

void main() {
  group('LiveWorkoutNotificationService', () {
    late TestNotificationsPlugin notificationsPlugin;
    late LiveWorkoutNotificationService service;

    setUp(() {
      notificationsPlugin = TestNotificationsPlugin();
      service = LiveWorkoutNotificationService.withDependencies(
        notificationsPlugin: notificationsPlugin,
      );
    });

    tearDown(() async {
      await service.stopService();
    });

    test(
      'initialize wires callbacks and creates the notification channel',
      () async {
        var nextSetTapped = 0;
        service.setNextSetCallback(() {
          nextSetTapped += 1;
        });

        await service.initialize();

        expect(notificationsPlugin.initializationSettings, isNotNull);
        expect(notificationsPlugin.createdChannels, hasLength(1));
        expect(
          notificationsPlugin.createdChannels.single.id,
          notificationChannelId,
        );
        expect(
          notificationsPlugin.initializationSettings!.android,
          isA<AndroidInitializationSettings>(),
        );
        expect(notificationsPlugin.onDidReceiveNotificationResponse, isNotNull);

        notificationsPlugin.onDidReceiveNotificationResponse!(
          const NotificationResponse(
            notificationResponseType:
                NotificationResponseType.selectedNotificationAction,
            actionId: 'next_set',
          ),
        );
        notificationsPlugin.onDidReceiveNotificationResponse!(
          const NotificationResponse(
            notificationResponseType:
                NotificationResponseType.selectedNotificationAction,
            actionId: 'ignored',
          ),
        );

        expect(nextSetTapped, 1);
      },
    );

    test('neither the start nor a workout asks for permission', () async {
      await service.initialize();
      await service.startService(buildSession(), 0, 1);
      await service.updateNotification(buildSession(), 1, 0);

      expect(notificationsPlugin.requestPermissionCallCount, 0);
      final ios = notificationsPlugin.initializationSettings!.iOS!;
      expect(
        (
          ios.requestAlertPermission,
          ios.requestBadgePermission,
          ios.requestSoundPermission,
        ),
        (false, false, false),
      );
    });

    test('permission is asked for once in a run of the app', () async {
      notificationsPlugin.permissionGranted = false;

      await service.askPermission();
      await service.askPermission();

      expect(notificationsPlugin.requestPermissionCallCount, 1);
    });

    test('the workout notification shows up once permission is given', () {
      // The system drops what is shown without permission.
      notificationsPlugin.permissionGranted = false;
      fakeAsync((async) {
        unawaited(service.startService(buildSession(), 0, 1));
        async.flushMicrotasks();
        notificationsPlugin.shownNotifications.clear();

        notificationsPlugin.permissionGranted = true;
        unawaited(service.askPermission());
        async.elapse(const Duration(seconds: 1));

        expect(
          notificationsPlugin.shownNotifications.single.id,
          notificationId,
        );
      });
    });

    test(
      'startService shows the initial notification and periodic updates',
      () {
        fakeAsync((async) {
          unawaited(
            service.startService(
              buildSession(startedAt: DateTime(2024, 1, 1, 10)),
              0,
              1,
            ),
          );
          async.flushMicrotasks();

          expect(service.isServiceRunning, isTrue);
          expect(notificationsPlugin.shownNotifications, hasLength(1));

          final firstNotification =
              notificationsPlugin.shownNotifications.single;
          expect(firstNotification.id, notificationId);
          expect(firstNotification.title, startsWith('bench-press | '));
          // Planned differently, so the second set keeps its own weight.
          expect(firstNotification.body, 'Set 2 of 2, 70 kg × 8 | Next: row');
          expect(firstNotification.payload, 'active_workout_screen');
          expect(firstNotification.notificationDetails!.android!.progress, 33);
          expect(
            firstNotification.notificationDetails!.android!.subText,
            '1 of 3 sets done',
          );

          async.elapse(const Duration(seconds: 1));
          async.flushMicrotasks();

          expect(notificationsPlugin.shownNotifications, hasLength(2));
        });
      },
    );

    test(
      'updateNotification starts the service when it is not already running',
      () async {
        await service.updateNotification(buildSession(), 0, 1);

        expect(service.isServiceRunning, isTrue);
        expect(notificationsPlugin.shownNotifications, hasLength(1));
      },
    );

    test(
      'updateNotification refreshes notification content for an active service',
      () async {
        await service.startService(buildSession(), 0, 1);

        await service.updateNotification(buildSession(), 1, 0);

        expect(notificationsPlugin.shownNotifications, hasLength(2));
        expect(
          notificationsPlugin.shownNotifications.last.title,
          startsWith('row | '),
        );
        expect(
          notificationsPlugin.shownNotifications.last.body,
          'Set 1 of 1, 12 reps | Final exercise!',
        );
        expect(
          notificationsPlugin
              .shownNotifications
              .last
              .notificationDetails!
              .android!
              .subText,
          '1 of 3 sets done',
        );
      },
    );

    test(
      'stopService cancels the notification and stops timer updates',
      () async {
        await service.initialize();

        fakeAsync((async) {
          unawaited(service.startService(buildSession(), 0, 1));
          async.flushMicrotasks();
          expect(notificationsPlugin.shownNotifications, hasLength(1));

          unawaited(service.stopService());
          async.flushMicrotasks();

          expect(service.isServiceRunning, isFalse);
          expect(
            notificationsPlugin.cancelledNotificationIds,
            contains(notificationId),
          );

          async.elapse(const Duration(seconds: 2));
          async.flushMicrotasks();

          expect(notificationsPlugin.shownNotifications, hasLength(1));
        });
      },
    );

    test('the next-set action works in the second workout too', () async {
      var nextSetTapped = 0;
      service.setNextSetCallback(() => nextSetTapped++);
      await service.initialize();
      await service.startService(buildSession(), 0, 1);
      await service.stopService();
      await service.startService(buildSession(), 0, 1);

      notificationsPlugin.onDidReceiveNotificationResponse!(
        const NotificationResponse(
          notificationResponseType:
              NotificationResponseType.selectedNotificationAction,
          actionId: 'next_set',
        ),
      );

      expect(nextSetTapped, 1);
    });

    group('the rest notification', () {
      final end = DateTime(2026, 6, 1, 18);
      const id = restOverNotificationId;

      test('is scheduled in UTC, shortly after the end', () async {
        await service.scheduleRestOver(end, vibrate: true);

        final due = notificationsPlugin.dueAt[id]! as tz.TZDateTime;
        expect(due.location.name, 'UTC');
        expect(due.isAtSameMomentAs(end.add(restOverGrace)), isTrue);
        final scheduled = notificationsPlugin.pending[id]!;
        expect(scheduled.title, 'Rest is over');
        expect(notificationsPlugin.requestPermissionCallCount, 0);
      });

      test('is replaced when the end moves', () async {
        await service.scheduleRestOver(end, vibrate: true);

        final later = end.add(const Duration(seconds: 30));
        await service.scheduleRestOver(later, vibrate: true);

        expect(notificationsPlugin.pending, hasLength(1));
        expect(
          notificationsPlugin.dueAt[id]!.isAtSameMomentAs(
            later.add(restOverGrace),
          ),
          isTrue,
        );
      });

      test('can be cancelled', () async {
        await service.scheduleRestOver(end, vibrate: true);

        await service.cancelRestOver();

        expect(notificationsPlugin.pending, isEmpty);
        expect(notificationsPlugin.cancelledNotificationIds.last, id);
      });

      test('is taken over by the app without a second one', () async {
        await service.scheduleRestOver(end, vibrate: true);

        await service.showRestOver(vibrate: true);

        expect(notificationsPlugin.pending, isEmpty);
        expect(notificationsPlugin.shownNotifications.single.id, id);
      });

      test('is not shown again after the system showed it', () async {
        await service.scheduleRestOver(end, vibrate: true);
        notificationsPlugin.deliver(id);
        final cancels = notificationsPlugin.cancelledNotificationIds.length;

        await service.showRestOver(vibrate: true);

        expect(notificationsPlugin.shownNotifications, hasLength(1));
        expect(
          notificationsPlugin.cancelledNotificationIds,
          hasLength(cancels),
        );
      });

      test('buzzes only if switched on and stays hidden in the app', () async {
        await service.showRestOver(vibrate: true);
        await service.showRestOver(vibrate: false);

        final [buzzing, silent] = notificationsPlugin.shownNotifications;
        final android = buzzing.notificationDetails!.android!;
        final quiet = silent.notificationDetails!.android!;
        expect(android.enableVibration, isTrue);
        expect(quiet.enableVibration, isFalse);
        expect(quiet.channelId, isNot(android.channelId));
        final apple = buzzing.notificationDetails!.iOS!;
        expect(
          (apple.presentAlert, apple.presentBanner, apple.presentList),
          (false, false, false),
        );
      });
    });

    test('goals are shown in minutes or in the unit of the user', () async {
      addTearDown(UserService.instance.resetForTesting);
      UserService.instance.currentProfileForTesting = UserData(
        name: 'Test',
        units: Units.imperial,
        weightHistory: const [],
        createdAt: DateTime(2026),
      );
      await service.startService(buildSession(), 0, 1);
      expect(
        notificationsPlugin.shownNotifications.last.body,
        contains('154.5 lb × 8'),
      );

      final cardio = WorkoutExercise(
        workoutId: 'workout-1',
        exerciseSlug: 'bike',
        exerciseDetail: Exercise(
          slug: 'bike',
          name: 'Bike',
          primaryMuscleGroup: MuscleGroup.cardio,
          secondaryMuscleGroups: const [],
          instructions: const [],
          image: '',
          animation: '',
          type: ExerciseType.cardio,
        ),
        sets: [
          WorkoutSet(
            workoutExerciseId: 'bike',
            setIndex: 0,
            targetDurationSeconds: 900,
          ),
        ],
      );
      await service.updateNotification(buildSession(exercises: [cardio]), 0, 0);
      expect(
        notificationsPlugin.shownNotifications.last.body,
        contains(', 15 min |'),
      );
    });

    test(
      'restartServiceIfNeeded only restarts for a stopped in-progress session',
      () async {
        await service.restartServiceIfNeeded(buildSession(), 0, 1);

        expect(service.isServiceRunning, isTrue);
        expect(notificationsPlugin.shownNotifications, hasLength(1));

        final shownCountAfterRestart =
            notificationsPlugin.shownNotifications.length;
        await service.restartServiceIfNeeded(buildSession(), 0, 1);
        await service.stopService();
        await service.restartServiceIfNeeded(
          buildSession(status: WorkoutStatus.completed),
          0,
          1,
        );
        await service.restartServiceIfNeeded(null, 0, 1);

        expect(
          notificationsPlugin.shownNotifications.length,
          shownCountAfterRestart,
        );
      },
    );

    test(
      'restartServiceIfNeeded resumes the supplied workout position after a stop',
      () async {
        await service.startService(buildSession(), 0, 1);
        await service.stopService();

        await service.restartServiceIfNeeded(buildSession(), 1, 0);

        expect(service.isServiceRunning, isTrue);
        expect(
          notificationsPlugin.shownNotifications.last.title,
          startsWith('row | '),
        );
        expect(
          notificationsPlugin.shownNotifications.last.body,
          'Set 1 of 1, 12 reps | Final exercise!',
        );
      },
    );

    test(
      'stopService is a no-op when the service is already stopped',
      () async {
        await service.stopService();

        expect(service.isServiceRunning, isFalse);
        expect(notificationsPlugin.cancelledNotificationIds, isEmpty);
      },
    );
  });
}
