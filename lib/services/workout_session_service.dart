import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';
import 'package:uuid/uuid.dart';
import '../models/exercise.dart';
import '../models/workout.dart';
import '../models/workout_achievement.dart';
import '../models/workout_exercise.dart';
import '../models/workout_set.dart';
import 'dao/workout_achievement_dao.dart';
import 'dao/workout_dao.dart';
import 'dao/workout_exercise_dao.dart';
import 'dao/workout_set_dao.dart';
import 'exercise_service.dart';
import 'insights/insight_feed_service.dart';
import 'insights_service.dart';
import 'live_workout_notification_service.dart';
import 'user_service.dart';
import 'workout_achievement_service.dart';
import 'workout_service.dart';

// policy: allow-public-api shown to the user when a workout cannot start.
class WorkoutInProgressException implements Exception {
  const WorkoutInProgressException();

  @override
  String toString() => 'Finish or discard the current workout first.';
}

class WorkoutSessionService extends ChangeNotifier {
  static final WorkoutSessionService _instance =
      WorkoutSessionService._internal();
  final Logger _logger = Logger('WorkoutSessionService');

  factory WorkoutSessionService() => _instance;
  WorkoutSessionService._internal();

  static WorkoutSessionService get instance => _instance;

  // Inject DAOs
  WorkoutDao _workoutDao = WorkoutDao();
  WorkoutAchievementDao _workoutAchievementDao = WorkoutAchievementDao();
  WorkoutExerciseDao _workoutExerciseDao = WorkoutExerciseDao();
  WorkoutSetDao _workoutSetDao = WorkoutSetDao();

  // Allow for mock injection in tests
  @visibleForTesting
  set workoutDao(WorkoutDao dao) => _workoutDao = dao;
  @visibleForTesting
  set workoutAchievementDao(WorkoutAchievementDao dao) =>
      _workoutAchievementDao = dao;
  @visibleForTesting
  set workoutExerciseDao(WorkoutExerciseDao dao) => _workoutExerciseDao = dao;
  @visibleForTesting
  set workoutSetDao(WorkoutSetDao dao) => _workoutSetDao = dao;

  // Notification service (injectable for tests)
  NotificationServiceAPI _notificationService =
      LiveWorkoutNotificationService();
  @visibleForTesting
  set notificationService(NotificationServiceAPI service) =>
      _notificationService = service;

  // Exercise service (injectable for tests)
  ExerciseService _exerciseService = ExerciseService.instance;
  @visibleForTesting
  set exerciseService(ExerciseService svc) => _exerciseService = svc;

  Future<void> Function(double value, DateTime timestamp) _recordWeightEntry =
      (value, timestamp) => UserService.instance.recordWeightEntry(
        value: value,
        timestamp: timestamp,
      );
  @visibleForTesting
  set recordWeightEntry(
    Future<void> Function(double value, DateTime timestamp) callback,
  ) => _recordWeightEntry = callback;

  WorkoutAchievementService _achievementService =
      WorkoutAchievementService.instance;
  @visibleForTesting
  set achievementService(WorkoutAchievementService service) =>
      _achievementService = service;

  Workout? _currentSession;
  @visibleForTesting
  set currentSession(Workout? session) {
    _currentSession = session;
    notifyListeners();
  }

  int _currentExerciseIndex = 0;
  int _currentSetIndex = 0;

  Workout? get currentSession => _currentSession;
  int get currentExerciseIndex => _currentExerciseIndex;
  int get currentSetIndex => _currentSetIndex;
  bool get hasActiveSession {
    final session = _currentSession;
    return session != null && session.status == WorkoutStatus.inProgress;
  }

  Future<void>? _lastChange;

  /// Runs session changes one at a time. Each one reads the session when it
  /// starts, so it builds on everything that came before it.
  Future<T> _serialized<T>(Future<T> Function() change) {
    final previous = _lastChange;
    final result = previous == null ? change() : previous.then((_) => change());
    late final Future<void> settled;
    settled = result.then<void>((_) {}, onError: (Object _) {}).whenComplete(
      () {
        if (identical(_lastChange, settled)) {
          _lastChange = null;
        }
      },
    );
    _lastChange = settled;
    return result;
  }

  /// Runs a step whose failure must not undo or block the change it follows.
  Future<void> _attempt(String step, Future<void> Function() action) async {
    try {
      await action();
    } catch (e, stackTrace) {
      _logger.severe('Failed to $step', e, stackTrace);
    }
  }

  Future<void> _updateNotification() =>
      _attempt('update the notification', () async {
        final session = _currentSession;
        if (session != null && hasActiveSession) {
          await _notificationService.updateNotification(
            session,
            _currentExerciseIndex,
            _currentSetIndex,
          );
        }
      });

  void initializeNotificationCallback() {
    _logger.info('Initializing notification callback');
    _notificationService.setNextSetCallback(() {
      if (hasActiveSession) {
        _logger.fine('Notification callback triggered for next set');
        unawaited(_attempt('advance to the next set', nextSet));
      }
    });
  }

  @visibleForTesting
  WorkoutExercise cloneTemplateExerciseForSession(
    WorkoutExercise templateExercise,
    String sessionId,
    int orderIndex,
  ) {
    // Create a new session-scoped exercise with a fresh ID and correct foreign keys
    final clonedExercise = WorkoutExercise(
      workoutTemplateId: null,
      workoutId: sessionId,
      exerciseSlug: templateExercise.exerciseSlug,
      notes: templateExercise.notes,
      orderIndex: orderIndex,
      exerciseDetail: templateExercise.exerciseDetail,
      sets: const [],
    );

    // Deep-clone sets with fresh IDs and link them to the cloned exercise
    final clonedSets = <WorkoutSet>[];
    for (int j = 0; j < templateExercise.sets.length; j++) {
      final s = templateExercise.sets[j];
      clonedSets.add(
        WorkoutSet(
          workoutExerciseId: clonedExercise.id,
          setIndex: j,
          targetReps: s.targetReps,
          targetWeight: s.targetWeight,
          targetRestSeconds: s.targetRestSeconds,
          targetDurationSeconds: s.targetDurationSeconds,
          targetDifficulty: s.targetDifficulty,
          actualReps: null,
          actualWeight: null,
          actualDurationSeconds: null,
          actualDifficulty: null,
          isCompleted: false,
        ),
      );
    }

    return clonedExercise.copyWith(sets: clonedSets);
  }

  @visibleForTesting
  Future<void> enrichExercisesWithDetails(
    List<WorkoutExercise> exercises,
  ) async {
    try {
      if (_exerciseService.exercises.isEmpty) {
        await _exerciseService.loadExercises();
      }
      final all = _exerciseService.allExercises;
      final bySlug = {for (final e in all) e.slug: e};
      for (int i = 0; i < exercises.length; i++) {
        final slug = exercises[i].exerciseSlug;
        final detail = bySlug[slug];
        exercises[i] = exercises[i].copyWith(exerciseDetail: detail);
      }
    } catch (e) {
      _logger.fine('Could not enrich exercises with details: $e');
    }
  }

  Future<void> loadActiveSession() => _serialized(_loadActiveSession);

  Future<void> _loadActiveSession() async {
    try {
      final session = await _readNewestSession();
      _currentSession = session;
      _moveToFirstOpenSet();
      _logger.info('Active session: ${session?.id ?? 'none'}');
    } catch (e, stackTrace) {
      _logger.severe('Failed to load active session', e, stackTrace);
      await _clearActiveSession();
      return;
    }

    final session = _currentSession;
    if (session != null && session.exercises.isNotEmpty) {
      await _attempt(
        'restart the notification',
        () => _notificationService.restartServiceIfNeeded(
          session,
          _currentExerciseIndex,
          _currentSetIndex,
        ),
      );
    }
    notifyListeners();
  }

  Future<Workout?> _readNewestSession() async {
    final sessions = await _workoutDao.getInProgressWorkouts();
    if (sessions.isEmpty) {
      return null;
    }
    final epoch = DateTime.fromMillisecondsSinceEpoch(0);
    final newest = sessions.reduce(
      (a, b) => (b.startedAt ?? epoch).isAfter(a.startedAt ?? epoch) ? b : a,
    );
    final exercises = await _workoutExerciseDao.getWithSetsByWorkoutIds([
      newest.id,
    ]);
    await enrichExercisesWithDetails(exercises);
    return newest.copyWith(exercises: exercises);
  }

  /// The position is not stored, so a restored session continues at the first
  /// set that is not completed.
  void _moveToFirstOpenSet() {
    _currentExerciseIndex = 0;
    _currentSetIndex = 0;
    final exercises = _currentSession?.exercises ?? const <WorkoutExercise>[];
    for (final (exerciseIndex, exercise) in exercises.indexed) {
      final setIndex = exercise.sets.indexWhere((set) => !set.isCompleted);
      if (setIndex != -1) {
        _currentExerciseIndex = exerciseIndex;
        _currentSetIndex = setIndex;
        return;
      }
    }
  }

  /// Starts a workout from a template. Throws a [WorkoutInProgressException]
  /// if the running workout has completed sets, which would be lost.
  Future<Workout> startWorkout(Workout template) => _serialized(() async {
    final sessionId = const Uuid().v4();
    final exercises = [
      for (final (index, exercise) in template.exercises.indexed)
        cloneTemplateExerciseForSession(exercise, sessionId, index),
    ];
    await enrichExercisesWithDetails(exercises);
    return _startSession(
      Workout(
        id: sessionId,
        name: template.name,
        description: template.description,
        iconCodePoint: template.iconCodePoint,
        colorValue: template.colorValue,
        folderId: template.folderId,
        notes: template.notes,
        status: WorkoutStatus.inProgress,
        templateId: template.id,
        startedAt: DateTime.now(),
        exercises: exercises,
      ),
    );
  });

  /// Starts an empty workout, under the same condition as [startWorkout].
  Future<Workout> startFreeWorkout() => _serialized(
    () => _startSession(
      Workout(
        name: 'Free Workout',
        status: WorkoutStatus.inProgress,
        startedAt: DateTime.now(),
      ),
    ),
  );

  Future<Workout> _startSession(Workout session) async {
    final replaced = hasActiveSession ? _currentSession : null;
    if (replaced != null && replaced.completedSets > 0) {
      throw const WorkoutInProgressException();
    }

    await _workoutDao.saveWithExercises(session);
    if (replaced != null) {
      await _workoutDao.deleteWorkout(replaced.id);
      await _attempt('stop the notification', _notificationService.stopService);
    }
    _currentSession = session;
    _currentExerciseIndex = 0;
    _currentSetIndex = 0;
    _logger.info('Started session ${session.id}');

    if (session.exercises.isNotEmpty) {
      await _attempt(
        'start the notification',
        () => _notificationService.startService(session, 0, 0),
      );
    }
    notifyListeners();
    return session;
  }

  Future<void> addSet(String exerciseId) => _changeExercises((exercises) {
    final index = exercises.indexWhere((e) => e.id == exerciseId);
    if (index == -1) {
      return false;
    }
    final exercise = exercises[index];
    exercises[index] = exercise.copyWith(
      sets: [...exercise.sets, _nextSetFor(exercise)],
    );
    return true;
  });

  /// Removes a set. An exercise without sets is removed with it.
  Future<void> removeSet(String exerciseId, String setId) =>
      _changeExercises((exercises) {
        final index = exercises.indexWhere((e) => e.id == exerciseId);
        if (index == -1 || !exercises[index].sets.any((s) => s.id == setId)) {
          return false;
        }
        final sets = [...exercises[index].sets]
          ..removeWhere((s) => s.id == setId);
        if (sets.isEmpty) {
          exercises.removeAt(index);
        } else {
          exercises[index] = exercises[index].copyWith(sets: sets);
        }
        return true;
      });

  Future<void> moveExercise(String exerciseId, int newIndex) =>
      _changeExercises((exercises) {
        final index = exercises.indexWhere((e) => e.id == exerciseId);
        if (index == -1) {
          return false;
        }
        final exercise = exercises.removeAt(index);
        exercises.insert(newIndex.clamp(0, exercises.length), exercise);
        return true;
      });

  Future<void> addExercises(List<Exercise> selected) =>
      _changeExercises((exercises) {
        for (final detail in selected) {
          exercises.add(_newSessionExercise(detail));
        }
        return selected.isNotEmpty;
      });

  Future<void> _changeExercises(
    bool Function(List<WorkoutExercise> exercises) change,
  ) => _serialized(() async {
    final session = _currentSession;
    if (session == null) {
      _logger.warning('No active session to change');
      return;
    }
    final exercises = [...session.exercises];
    if (!change(exercises)) {
      _logger.warning('Ignoring a change that no longer applies');
      return;
    }
    _keepPosition(session.exercises, exercises);
    await _saveSession(session.copyWith(exercises: exercises));
  });

  /// Keeps the current exercise and set pointing at something that exists.
  void _keepPosition(
    List<WorkoutExercise> before,
    List<WorkoutExercise> after,
  ) {
    final currentId = _currentExerciseIndex < before.length
        ? before[_currentExerciseIndex].id
        : null;
    final index = after.indexWhere((e) => e.id == currentId);
    if (index == -1) {
      _currentExerciseIndex = 0;
      _currentSetIndex = 0;
      return;
    }
    _currentExerciseIndex = index;
    final lastSetIndex = after[index].sets.length - 1;
    _currentSetIndex = _currentSetIndex.clamp(0, max(0, lastSetIndex));
  }

  /// A set that repeats the goal and the values of the last one.
  WorkoutSet _nextSetFor(WorkoutExercise exercise) {
    final last = exercise.sets.isNotEmpty ? exercise.sets.last : null;
    final isCardio = exercise.exerciseDetail?.type == ExerciseType.cardio;
    final hasGoal = isCardio
        ? last?.targetDurationSeconds != null
        : last?.targetReps != null;
    return WorkoutSet(
      workoutExerciseId: exercise.id,
      setIndex: exercise.sets.length,
      targetReps: last?.targetReps,
      targetWeight: last?.targetWeight,
      targetRestSeconds: last?.targetRestSeconds,
      targetDurationSeconds: last?.targetDurationSeconds,
      targetDifficulty: last?.targetDifficulty,
      actualReps: last?.actualReps ?? (isCardio || hasGoal ? null : 10),
      actualWeight: last?.actualWeight,
      actualDurationSeconds:
          last?.actualDurationSeconds ?? (isCardio && !hasGoal ? 600 : null),
      actualDifficulty: last?.actualDifficulty,
    );
  }

  WorkoutExercise _newSessionExercise(Exercise detail) {
    final id = const Uuid().v4();
    final isCardio = detail.type == ExerciseType.cardio;
    return WorkoutExercise(
      id: id,
      workoutId: _currentSession!.id,
      exerciseSlug: detail.slug,
      exerciseDetail: detail,
      notes: '',
      sets: [
        WorkoutSet(
          workoutExerciseId: id,
          setIndex: 0,
          targetReps: isCardio ? null : 10,
          targetWeight: isCardio ? null : 0.0,
          targetDurationSeconds: isCardio ? 600 : null,
        ),
      ],
    );
  }

  Future<void> _saveSession(Workout session) async {
    final numbered = _withPositions(session);
    await _workoutDao.saveWithExercises(numbered);
    _currentSession = numbered;
    await _updateNotification();
    notifyListeners();
  }

  /// Numbers the exercises and sets in the order they are listed.
  Workout _withPositions(Workout session) => session.copyWith(
    exercises: [
      for (final (exerciseIndex, exercise) in session.exercises.indexed)
        exercise.copyWith(
          orderIndex: exerciseIndex,
          sets: [
            for (final (setIndex, set) in exercise.sets.indexed)
              set.copyWith(setIndex: setIndex),
          ],
        ),
    ],
  );

  Future<void> nextSet() => _serialized(_nextSet);

  Future<void> _nextSet() async {
    final session = _currentSession;
    if (session == null ||
        !hasActiveSession ||
        _currentExerciseIndex >= session.exercises.length) {
      _logger.warning('There is no set to advance from');
      return;
    }

    final exercise = session.exercises[_currentExerciseIndex];
    if (_currentSetIndex < exercise.sets.length) {
      final set = exercise.sets[_currentSetIndex];
      if (!set.isCompleted) {
        await _changeSet(exercise.id, set.id, _completedWithGoals);
      }
    }
    if (_currentSession == null) {
      _logger.warning('Session was cleared while advancing to next set');
      return;
    }

    if (_currentSetIndex < exercise.sets.length - 1) {
      _currentSetIndex++;
    } else if (_currentExerciseIndex < session.exercises.length - 1) {
      _currentExerciseIndex++;
      _currentSetIndex = 0;
    }
    await _updateNotification();
    notifyListeners();
  }

  Future<void> updateSet(
    String exerciseId,
    String setId, {
    int? targetReps,
    double? targetWeight,
    int? actualReps,
    double? actualWeight,
    int? actualDurationSeconds,
    int? actualDifficulty,
    bool? isCompleted,
    Set<SetValue> cleared = const {},
  }) => _serialized(
    () => _changeSet(
      exerciseId,
      setId,
      (set) => _withoutValues(
        set.copyWith(
          targetReps: targetReps ?? set.targetReps,
          targetWeight: targetWeight ?? set.targetWeight,
          actualReps: actualReps ?? set.actualReps,
          actualWeight: actualWeight ?? set.actualWeight,
          actualDurationSeconds:
              actualDurationSeconds ?? set.actualDurationSeconds,
          actualDifficulty: actualDifficulty ?? set.actualDifficulty,
          isCompleted: isCompleted ?? set.isCompleted,
        ),
        cleared,
      ),
    ),
  );

  /// Stores the changed set and makes it the current one.
  Future<void> _changeSet(
    String exerciseId,
    String setId,
    WorkoutSet Function(WorkoutSet set) change,
  ) async {
    final session = _currentSession;
    final exerciseIndex =
        session?.exercises.indexWhere((e) => e.id == exerciseId) ?? -1;
    if (session == null || exerciseIndex == -1) {
      _logger.warning('Exercise $exerciseId is not in the active session');
      return;
    }
    final exercise = session.exercises[exerciseIndex];
    final setIndex = exercise.sets.indexWhere((s) => s.id == setId);
    if (setIndex == -1) {
      _logger.warning('Set $setId is not in exercise $exerciseId');
      return;
    }

    final changed = change(exercise.sets[setIndex]);
    await _workoutSetDao.updateWorkoutSet(changed);

    _currentExerciseIndex = exerciseIndex;
    _currentSetIndex = setIndex;
    _currentSession = session.copyWith(
      exercises: [...session.exercises]
        ..[exerciseIndex] = exercise.copyWith(
          sets: [...exercise.sets]..[setIndex] = changed,
        ),
    );
    await _updateNotification();
    notifyListeners();
  }

  WorkoutSet _withoutValues(WorkoutSet set, Set<SetValue> cleared) =>
      set.copyWith(
        actualReps: cleared.contains(SetValue.reps) ? null : set.actualReps,
        actualWeight: cleared.contains(SetValue.weight)
            ? null
            : set.actualWeight,
        actualDurationSeconds: cleared.contains(SetValue.duration)
            ? null
            : set.actualDurationSeconds,
        actualDifficulty: cleared.contains(SetValue.difficulty)
            ? null
            : set.actualDifficulty,
      );

  /// Records the goal for every value the user left empty.
  WorkoutSet _completedWithGoals(WorkoutSet set) => set.copyWith(
    isCompleted: true,
    actualReps: set.actualReps ?? set.targetReps,
    actualWeight: set.actualWeight ?? set.targetWeight,
    actualDurationSeconds:
        set.actualDurationSeconds ?? set.targetDurationSeconds,
    actualDifficulty: set.actualDifficulty ?? set.targetDifficulty,
  );

  Future<void> toggleSetCompletion(String exerciseId, String setId) =>
      _serialized(
        () => _changeSet(
          exerciseId,
          setId,
          (set) => set.isCompleted
              ? set.copyWith(isCompleted: false)
              : _completedWithGoals(set),
        ),
      );

  Future<Workout> completeWorkout({
    String? notes,
    int? mood,
    Duration? durationOverride,
    double? postWorkoutWeight,
  }) => _serialized(
    () => _completeWorkout(
      notes: notes,
      mood: mood,
      durationOverride: durationOverride,
      postWorkoutWeight: postWorkoutWeight,
    ),
  );

  Duration _roundUpToMinute(Duration duration) => duration.inSeconds % 60 != 0
      ? Duration(minutes: duration.inMinutes + 1)
      : duration;

  Future<Workout> _completeWorkout({
    String? notes,
    int? mood,
    Duration? durationOverride,
    double? postWorkoutWeight,
  }) async {
    final session = _currentSession;
    if (session == null) {
      _logger.severe('No active workout session to complete');
      throw Exception('No active workout session');
    }

    final now = DateTime.now();
    final startTime = session.startedAt ?? now;
    final duration =
        durationOverride ?? _roundUpToMinute(now.difference(startTime));
    // The clock can move back during a workout.
    final endTime = duration.isNegative ? startTime : startTime.add(duration);
    final completed = session.copyWith(
      status: WorkoutStatus.completed,
      completedAt: endTime,
      notes: notes,
      mood: mood,
    );
    await _workoutDao.updateWorkout(completed);
    _logger.info('Completed session ${completed.id}');

    // The workout is saved. Reporting a failure from here on would make the
    // user complete it a second time.
    var achievements = const <WorkoutAchievement>[];
    await _attempt('award achievements', () async {
      final awarded = await _achievementService.evaluateForWorkout(
        completed,
        history: WorkoutService.instance.workouts,
        earnedAt: endTime,
      );
      await _workoutAchievementDao.replaceAchievementsForWorkout(
        completed.id,
        awarded,
      );
      achievements = awarded;
    });
    if (postWorkoutWeight != null) {
      await _attempt(
        'record the post-workout weight',
        () => _recordWeightEntry(postWorkoutWeight, endTime),
      );
    }

    // Screens read the insights again as soon as the history reloads.
    await InsightsService.instance.clearCache();
    await InsightFeedService.instance.invalidateCache();
    await WorkoutService.instance.loadData();
    await _clearActiveSession();
    return completed.copyWith(achievements: achievements);
  }

  Future<void> clearActiveSession({bool deleteFromDb = false}) =>
      _serialized(() => _clearActiveSession(deleteFromDb: deleteFromDb));

  Future<void> _clearActiveSession({bool deleteFromDb = false}) async {
    final session = _currentSession;
    if (deleteFromDb && session != null) {
      await _workoutDao.deleteWorkout(session.id);
      _logger.info('Deleted session ${session.id}');
    }

    _currentSession = null;
    _currentExerciseIndex = 0;
    _currentSetIndex = 0;
    await _attempt('stop the notification', _notificationService.stopService);
    notifyListeners();
  }

  // Helper methods for UI
  String formatDuration(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    final seconds = duration.inSeconds.remainder(60);

    if (hours > 0) {
      return '$hours:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    } else {
      return '$minutes:${seconds.toString().padLeft(2, '0')}';
    }
  }

  /// A stored weight as a number in the unit of the profile.
  String formatWeight(double weight) {
    return UserService.instance.displayWeight(weight).toStringAsFixed(1);
  }
}
