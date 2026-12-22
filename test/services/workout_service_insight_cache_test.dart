import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:zenith/services/database_helper.dart';
import 'package:zenith/services/insights/cache/insights_cache_store.dart';
import 'package:zenith/services/insights_service.dart';
import 'package:zenith/services/live_workout_notification_service.dart';
import 'package:zenith/services/workout_service.dart';
import 'package:zenith/services/workout_session_service.dart';

/// Completing and deleting a workout must not leave old numbers cached.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const feedCache = InsightsCacheStore(cacheKey: 'insight_feed_cache');
  final sessions = WorkoutSessionService.instance;
  final workouts = WorkoutService.instance;
  late Directory documents;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
    sessions.notificationService = _NoNotifications();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    documents = Directory.systemTemp.createTempSync('zenith_insights');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => documents.path,
        );
    await workouts.loadData();
    await InsightsService.instance.clearCache();
  });

  tearDown(() async {
    await DatabaseHelper().close();
    documents.deleteSync(recursive: true);
  });

  Future<int> cachedWorkoutCount() async =>
      (await InsightsService.instance.getWorkoutInsights(
        monthsBack: 1,
      )).totalWorkouts;

  Future<void> cacheFeed() => feedCache.save(
    cache: {'entry': <String, dynamic>{}},
    lastUpdate: DateTime.now(),
  );

  Future<String> completeAWorkout() async {
    await sessions.startFreeWorkout();
    return (await sessions.completeWorkout()).id;
  }

  test('completing a workout clears the insight caches', () async {
    expect(await cachedWorkoutCount(), 0);
    await cacheFeed();

    await completeAWorkout();

    expect(await cachedWorkoutCount(), 1);
    expect(await feedCache.load(), isNull);
  });

  test('deleting a workout clears the insight caches', () async {
    final id = await completeAWorkout();
    expect(await cachedWorkoutCount(), 1);
    await cacheFeed();

    await workouts.deleteWorkout(id);

    expect(await cachedWorkoutCount(), 0);
    expect(await feedCache.load(), isNull);
  });
}

class _NoNotifications extends Fake implements NotificationServiceAPI {
  @override
  Future<void> stopService() async {}
}
