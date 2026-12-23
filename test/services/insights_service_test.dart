import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zenith/models/workout.dart';
import 'package:zenith/services/insights/cache/insights_cache_store.dart';
import 'package:zenith/services/insights/insights_timeframe_resolver.dart';
import 'package:zenith/services/insights_service.dart';

import '../helpers/test_database.dart';

void main() {
  const store = InsightsCacheStore(cacheKey: 'insights_cache_kg');
  final service = InsightsService.instance;
  late List<Workout> history;
  late int loads;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await service.clearCache();
    loads = 0;
    history = [
      completedWorkout(
        DateTime(2026, 6, 1),
        id: 'a',
        name: 'Push',
        exercises: [
          exerciseWith([done(5, 100)], workoutId: 'a'),
        ],
      ),
    ];
    service.setWorkoutsProvider(() async {
      loads++;
      return history;
    });
  });

  tearDown(service.reset);

  Future<int> sessions([String slug = 'bench-press', bool refresh = false]) =>
      service
          .getExerciseInsights(exerciseName: slug, forceRefresh: refresh)
          .then((insights) => insights.totalSessions);

  test('longer timeframes have coarser points', () {
    expect(
      {
        for (final timeframe in ['1W', '1M', '3M', '6M', '1Y'])
          timeframe: InsightsService.getGroupingForTimeframe(timeframe),
      },
      {
        '1W': InsightsGrouping.day,
        '1M': InsightsGrouping.day,
        '3M': InsightsGrouping.week,
        '6M': InsightsGrouping.week,
        '1Y': InsightsGrouping.month,
      },
    );
  });

  test('workout names are listed once and sorted', () async {
    history = [
      for (final name in ['Push', 'Legs', '', 'Push'])
        completedWorkout(DateTime(2026, 6), name: name),
    ];

    expect(await service.getAvailableWorkoutNames(), ['Legs', 'Push']);
  });

  test('an unreadable history counts as empty', () async {
    service.setWorkoutsProvider(() async => throw StateError('no database'));

    expect(await service.getWorkouts(), isEmpty);
    expect(await sessions(), 0);
  });

  group('cache', () {
    test('is used until a refresh is forced', () async {
      expect(await sessions(), 1);
      history = [];

      expect(await sessions(), 1);
      expect(await sessions(' BENCH-press '), 1);
      expect(loads, 1);
      expect(await sessions('bench-press', true), 0);
      expect(await sessions(), 0);
    });

    test('keeps exercises and periods apart', () async {
      await sessions();

      expect(await sessions('squat'), 0);
      await service.getExerciseInsights(
        exerciseName: 'bench-press',
        monthsBack: 1,
      );
      expect(loads, 3);
    });

    test('shares one calculation between simultaneous requests', () async {
      expect(await Future.wait([sessions(), sessions()]), [1, 1]);
      expect(loads, 1);
    });

    test('ignores a calculation that began before it was cleared', () async {
      final slowHistory = Completer<List<Workout>>();
      service.setWorkoutsProvider(() => slowHistory.future);
      final outdated = sessions();

      await service.clearCache();
      service.setWorkoutsProvider(() async => []);
      final current = sessions();
      slowHistory.complete(history);

      expect((await outdated, await current), (1, 0));
      expect(await sessions(), 0);
    });

    test('survives a restart, but each value only for an hour', () async {
      String keyOf(String slug) =>
          InsightsTimeframeResolver.exerciseInsightsCacheKey(
            exerciseName: slug,
            monthsBack: 6,
            weeksBack: null,
            grouping: InsightsGrouping.week,
          );
      Map<String, dynamic> entry(Duration age) => {
        'updatedAt': DateTime.now().subtract(age).millisecondsSinceEpoch,
        'value': ExerciseInsights.empty('cached').toMap(),
      };
      await store.save(
        cache: {
          keyOf('fresh'): entry(const Duration(minutes: 50)),
          keyOf('stale'): entry(const Duration(minutes: 70)),
          keyOf('future'): entry(const Duration(minutes: -5)),
        },
        lastUpdate: DateTime.now(),
      );
      await service.initialize();
      Future<String> nameOf(String slug) => service
          .getExerciseInsights(exerciseName: slug)
          .then((insights) => insights.exerciseName);

      expect(await nameOf('fresh'), 'cached');
      expect(await nameOf('stale'), 'stale');
      expect(await nameOf('future'), 'future');
    });

    test('is rebuilt if the stored one cannot be read', () async {
      SharedPreferences.setMockInitialValues({'insights_cache_kg': '{broken'});

      await service.initialize();

      expect(await sessions(), 1);
    });
  });
}
