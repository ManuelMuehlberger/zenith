import 'dart:async';
import 'package:logging/logging.dart';
import '../models/insights.dart';
import '../models/workout.dart';
import 'insights/cache/insights_cache_store.dart';
import 'insights/exercise_insights_provider.dart';
import 'insights/insights_timeframe_resolver.dart';
import 'workout_service.dart';

export '../models/insights.dart';

class InsightsService {
  static final InsightsService _instance = InsightsService._internal();
  factory InsightsService() => _instance;
  InsightsService._internal();

  final Logger _logger = Logger('InsightsService');
  static InsightsService get instance => _instance;

  static const String _cacheKey = 'insights_cache_kg';
  static const Duration _cacheExpiry = Duration(hours: 1);

  final InsightsCacheStore _cacheStore = const InsightsCacheStore(
    cacheKey: _cacheKey,
  );

  static InsightsGrouping getGroupingForTimeframe(String timeframe) {
    if (timeframe == '1W' || timeframe == '1M') {
      return InsightsGrouping.day;
    } else if (timeframe == '3M' || timeframe == '6M') {
      return InsightsGrouping.week;
    } else {
      return InsightsGrouping.month;
    }
  }

  /// Holds each value with the time it was calculated.
  Map<String, dynamic> _cache = {};

  /// Counts how often the cache was cleared.
  int _cacheGeneration = 0;

  // Concurrency lock for calculations
  final Map<String, Future<dynamic>> _ongoingRequests = {};

  // For testing purposes, allow dependency injection
  Future<List<Workout>> Function()? _workoutsProvider;

  /// For testing purposes, allow injecting a custom workouts provider
  void setWorkoutsProvider(Future<List<Workout>> Function() provider) {
    _workoutsProvider = provider;
  }

  Future<List<Workout>> getWorkouts() async {
    _logger.fine('Getting workouts for insights calculation');
    try {
      if (_workoutsProvider != null) {
        _logger.fine('Using custom workouts provider');
        return await _workoutsProvider!();
      }
      return await WorkoutService.instance.getWorkoutsSortedByStartedAt();
    } catch (e) {
      _logger.severe('Failed to get workouts: $e');
      return [];
    }
  }

  // Deprecated: Use getWorkouts() instead
  Future<List<Workout>> _getWorkouts() => getWorkouts();

  Future<List<String>> getAvailableWorkoutNames() async {
    final workouts = await _getWorkouts();
    return workouts
        .where((w) => w.name.isNotEmpty)
        .map((w) => w.name)
        .toSet()
        .toList()
      ..sort();
  }

  Future<T> _withCache<T>({
    required String key,
    required Future<T> Function() calculator,
    required T Function(Map<String, dynamic>) fromMap,
    required Map<String, dynamic> Function(T) toMap,
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh) {
      final cachedItem = _getCachedItem<T>(key, fromMap);
      if (cachedItem != null) {
        return cachedItem;
      }
      final ongoing = _ongoingRequests[key];
      if (ongoing != null) {
        return await ongoing as T;
      }
    }

    final request = _calculate(key, calculator, toMap);
    _ongoingRequests[key] = request;
    try {
      return await request;
    } finally {
      if (identical(_ongoingRequests[key], request)) {
        unawaited(_ongoingRequests.remove(key));
      }
    }
  }

  Future<T> _calculate<T>(
    String key,
    Future<T> Function() calculator,
    Map<String, dynamic> Function(T) toMap,
  ) async {
    final generation = _cacheGeneration;
    final result = await calculator();
    // A result from before the cache was cleared is out of date.
    if (generation == _cacheGeneration) {
      await _updateCache(key, toMap(result));
    }
    return result;
  }

  T? _getCachedItem<T>(String key, T Function(Map<String, dynamic>) fromMap) {
    final entry = _cache[key];
    if (entry is! Map || entry['updatedAt'] is! int) {
      return null;
    }
    final updatedAt = DateTime.fromMillisecondsSinceEpoch(entry['updatedAt']);
    final age = DateTime.now().difference(updatedAt);
    if (age.isNegative || age >= _cacheExpiry) {
      return null;
    }
    return fromMap(Map<String, dynamic>.from(entry['value'] as Map));
  }

  Future<ExerciseInsights> getExerciseInsights({
    required String exerciseName,
    int monthsBack = 6,
    int? weeksBack,
    InsightsGrouping? grouping,
    bool forceRefresh = false,
  }) {
    final finalGrouping = InsightsTimeframeResolver.resolveGrouping(
      monthsBack: monthsBack,
      weeksBack: weeksBack,
      grouping: grouping,
    );

    final cacheKey = InsightsTimeframeResolver.exerciseInsightsCacheKey(
      exerciseName: exerciseName,
      monthsBack: monthsBack,
      weeksBack: weeksBack,
      grouping: finalGrouping,
    );
    return _withCache<ExerciseInsights>(
      key: cacheKey,
      calculator: () => ExerciseInsightsProvider().getData(
        exerciseName: exerciseName,
        monthsBack: monthsBack,
        weeksBack: weeksBack,
        grouping: finalGrouping,
      ),
      fromMap: (map) => ExerciseInsights.fromMap(map),
      toMap: (insights) => insights.toMap(),
      forceRefresh: forceRefresh,
    );
  }

  Future<void> _updateCache(String key, Map<String, dynamic> value) async {
    final now = DateTime.now();
    _cache[key] = {'updatedAt': now.millisecondsSinceEpoch, 'value': value};
    try {
      await _cacheStore.save(cache: _cache, lastUpdate: now);
    } catch (e) {
      _logger.severe('Failed to store the insights cache: $e');
    }
  }

  /// Never throws: the data change that made the cache stale is already saved.
  Future<void> clearCache() async {
    _cacheGeneration++;
    _cache = {};
    _ongoingRequests.clear();
    try {
      await _cacheStore.clear();
    } catch (e) {
      _logger.severe('Failed to clear insights cache: $e');
    }
  }

  /// For testing purposes only. Resets the singleton's state.
  void reset() {
    _logger.warning('Resetting InsightsService state for testing');
    _workoutsProvider = null;
    unawaited(clearCache());
  }

  /// Loads the values that were cached before the app was closed.
  Future<void> initialize() async {
    try {
      _cache = (await _cacheStore.load())?.cache ?? {};
    } catch (e) {
      _logger.warning('Failed to load insights cache, clearing it: $e');
      await clearCache();
    }
  }
}
