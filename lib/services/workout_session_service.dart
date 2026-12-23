import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';
import '../models/exercise.dart';
import '../models/workout.dart';
import '../models/workout_exercise.dart';
import '../models/workout_set.dart';
import 'dao/workout_achievement_dao.dart';
import 'dao/workout_dao.dart';
import 'dao/workout_exercise_dao.dart';
import 'dao/workout_set_dao.dart';
import 'exercise_service.dart';
import 'insights/insight_feed_service.dart';
import 'live_workout_notification_service.dart';
import 'user_service.dart';
import 'workout_achievement_service.dart';
import 'workout_service.dart';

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

  Future<void> _updateNotificationIfNeeded(Workout session) async {
    if (session.status != WorkoutStatus.inProgress) {
      return;
    }

    await _notificationService.updateNotification(
      session,
      _currentExerciseIndex,
      _currentSetIndex,
    );
  }

  void initializeNotificationCallback() {
    _logger.info('Initializing notification callback');
    _notificationService.setNextSetCallback(() {
      if (hasActiveSession) {
        _logger.fine('Notification callback triggered for next set');
        unawaited(nextSet());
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
      final all = _exerciseService.exercises;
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
    _logger.info('Loading active workout session');
    try {
      final inProgressWorkouts = await _workoutDao.getInProgressWorkouts();

      if (inProgressWorkouts.isNotEmpty) {
        final loadedSession = inProgressWorkouts.first;
        _currentSession = loadedSession;
        _logger.fine('Found active session with id: ${loadedSession.id}');

        final workoutExercises = await _workoutExerciseDao
            .getWorkoutExercisesByWorkoutId(loadedSession.id);

        final List<WorkoutExercise> exercisesWithSets = [];
        for (final workoutExercise in workoutExercises) {
          final sets = await _workoutSetDao.getWorkoutSetsByWorkoutExerciseId(
            workoutExercise.id,
          );
          exercisesWithSets.add(workoutExercise.copyWith(sets: sets));
        }

        await enrichExercisesWithDetails(exercisesWithSets);
        final hydratedSession = loadedSession.copyWith(
          exercises: exercisesWithSets,
        );
        _currentSession = hydratedSession;

        if (hydratedSession.status == WorkoutStatus.completed) {
          _logger.warning('Loaded session is already completed, clearing it');
          await _clearActiveSession();
        } else if (hydratedSession.exercises.isNotEmpty) {
          _logger.info('Restarting notification service for active session');
          await _notificationService.restartServiceIfNeeded(
            hydratedSession,
            _currentExerciseIndex,
            _currentSetIndex,
          );
        } else {
          _logger.info(
            'Active session has no exercises; skipping notification restart',
          );
        }
      } else {
        _logger.info('No active session found');
        _currentSession = null;
      }
    } catch (e) {
      _logger.severe('Failed to load active session: $e');
      await _clearActiveSession();
      return;
    }

    notifyListeners();
  }

  Future<Workout> startWorkout(Workout workout) =>
      _serialized(() => _startWorkout(workout));

  Future<Workout> _startWorkout(Workout workout) async {
    _logger.info('Starting new workout session from template: ${workout.id}');
    await _clearActiveSession();

    // Pre-generate session ID so cloned exercises can reference it
    final String sessionId = DateTime.now().millisecondsSinceEpoch.toString();

    final sessionExercises = <WorkoutExercise>[];

    // Populate lastReps and lastWeight from history (if available) while cloning
    for (int i = 0; i < workout.exercises.length; i++) {
      final templateExercise = workout.exercises[i];
      final exerciseSlug = templateExercise.exerciseSlug;

      // Fetch the last workout for this specific exercise
      final Workout? lastWorkout = await WorkoutService.instance
          .getLastWorkoutForExercise(exerciseSlug);

      // For now, we preserve template target values; history can be used to prefill actuals in the future
      final sourceExercise = lastWorkout != null
          ? templateExercise.copyWith(
              sets: List<WorkoutSet>.from(templateExercise.sets),
            )
          : templateExercise;

      // Clone to session-scoped exercise with fresh IDs and proper foreign keys
      final cloned = cloneTemplateExerciseForSession(
        sourceExercise,
        sessionId,
        i,
      );
      sessionExercises.add(cloned);
    }

    // Attach exercise details (name, muscle groups) by slug for UI
    await enrichExercisesWithDetails(sessionExercises);

    final session = Workout(
      id: sessionId,
      name: workout.name,
      description: workout.description,
      iconCodePoint: workout.iconCodePoint,
      colorValue: workout.colorValue,
      folderId: workout.folderId,
      notes: workout.notes,
      status: WorkoutStatus.inProgress,
      templateId: workout.id,
      startedAt: DateTime.now(),
      exercises: sessionExercises,
    );
    _currentSession = session;
    await _insertSession(session);

    _currentExerciseIndex = 0;
    _currentSetIndex = 0;

    if (session.exercises.isNotEmpty) {
      _logger.info('Starting notification service for new session');
      await _notificationService.startService(
        session,
        _currentExerciseIndex,
        _currentSetIndex,
      );
    }

    notifyListeners();
    return session;
  }

  Future<void> _insertSession(Workout session) async {
    await _workoutDao.insert(session);
    _logger.fine('Saved new session to database with id: ${session.id}');

    for (final exercise in session.exercises) {
      await _workoutExerciseDao.insert(exercise);
      for (final set in exercise.sets) {
        await _workoutSetDao.insert(set);
      }
    }
    _logger.fine('Saved exercises and sets for new session');
  }

  Future<Workout> startFreeWorkout() => _serialized(_startFreeWorkout);

  Future<Workout> _startFreeWorkout() async {
    _logger.info('Starting new free workout session');
    await _clearActiveSession();

    final session = Workout(
      name: 'Free Workout',
      status: WorkoutStatus.inProgress,
      templateId: null,
      startedAt: DateTime.now(),
      exercises: const [],
    );
    _currentSession = session;

    await _workoutDao.insert(session);
    _logger.fine('Saved new free session to database with id: ${session.id}');

    _currentExerciseIndex = 0;
    _currentSetIndex = 0;

    notifyListeners();
    return session;
  }

  /// Replaces the whole session. The app changes it through the methods below,
  /// which cannot overwrite newer edits with an older copy.
  @visibleForTesting
  Future<void> updateSession(Workout session) =>
      _serialized(() => _saveSession(session));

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
    if (_currentSetIndex >= after[index].sets.length) {
      _currentSetIndex = after[index].sets.length - 1;
    }
  }

  WorkoutSet _nextSetFor(WorkoutExercise exercise) {
    final last = exercise.sets.isNotEmpty ? exercise.sets.last : null;
    final isCardio = exercise.exerciseDetail?.type == ExerciseType.cardio;
    return WorkoutSet(
      workoutExerciseId: exercise.id,
      setIndex: exercise.sets.length,
      actualReps: isCardio ? null : (last?.actualReps ?? 10),
      actualWeight: isCardio ? null : last?.actualWeight,
      actualDurationSeconds: isCardio
          ? (last?.actualDurationSeconds ?? 600)
          : null,
      actualDifficulty: isCardio ? last?.actualDifficulty : null,
    );
  }

  WorkoutExercise _newSessionExercise(Exercise detail) {
    final id = '${DateTime.now().millisecondsSinceEpoch}_${detail.slug}_wex';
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
    _logger.fine('Updating session: ${session.id}');
    final persistedSession = await _persistSessionChildren(session);
    _currentSession = persistedSession;
    await _workoutDao.updateWorkout(persistedSession);
    await _updateNotificationIfNeeded(persistedSession);
    notifyListeners();
  }

  Future<Workout> _persistSessionChildren(Workout session) async {
    final persistedExercises = await _workoutExerciseDao
        .getWorkoutExercisesByWorkoutId(session.id);
    final persistedById = {
      for (final exercise in persistedExercises) exercise.id: exercise,
    };
    final currentExerciseIds = session.exercises.map((e) => e.id).toSet();

    for (final persistedExercise in persistedExercises) {
      if (!currentExerciseIds.contains(persistedExercise.id)) {
        await _workoutSetDao.deleteWorkoutSetsByWorkoutExerciseId(
          persistedExercise.id,
        );
        await _workoutExerciseDao.deleteWorkoutExercise(persistedExercise.id);
      }
    }

    final normalizedExercises = <WorkoutExercise>[];
    for (
      var exerciseIndex = 0;
      exerciseIndex < session.exercises.length;
      exerciseIndex++
    ) {
      final exercise = session.exercises[exerciseIndex];
      final normalizedSets = <WorkoutSet>[];

      for (var setIndex = 0; setIndex < exercise.sets.length; setIndex++) {
        normalizedSets.add(
          exercise.sets[setIndex].copyWith(
            workoutExerciseId: exercise.id,
            setIndex: setIndex,
          ),
        );
      }

      final normalizedExercise = exercise.copyWith(
        workoutTemplateId: null,
        workoutId: session.id,
        orderIndex: exerciseIndex,
        sets: normalizedSets,
      );
      normalizedExercises.add(normalizedExercise);

      if (persistedById.containsKey(normalizedExercise.id)) {
        await _workoutExerciseDao.updateWorkoutExercise(normalizedExercise);
      } else {
        await _workoutExerciseDao.insert(normalizedExercise);
      }

      final persistedSets = await _workoutSetDao
          .getWorkoutSetsByWorkoutExerciseId(normalizedExercise.id);
      final persistedSetIds = persistedSets.map((set) => set.id).toSet();
      final currentSetIds = normalizedSets.map((set) => set.id).toSet();

      for (final persistedSet in persistedSets) {
        if (!currentSetIds.contains(persistedSet.id)) {
          await _workoutSetDao.deleteWorkoutSet(persistedSet.id);
        }
      }

      for (final set in normalizedSets) {
        if (persistedSetIds.contains(set.id)) {
          await _workoutSetDao.updateWorkoutSet(set);
        } else {
          await _workoutSetDao.insert(set);
        }
      }
    }

    return session.copyWith(exercises: normalizedExercises);
  }

  Future<void> selectExercise(int index) =>
      _serialized(() => _selectExercise(index));

  Future<void> _selectExercise(int index) async {
    _logger.fine('Selecting exercise at index: $index');
    final session = _currentSession;
    if (session == null || index < 0 || index >= session.exercises.length) {
      _logger.warning('Invalid exercise index');
      return;
    }
    _currentExerciseIndex = index;
    _currentSetIndex = 0;
    await _workoutDao.updateWorkout(session);
    await _updateNotificationIfNeeded(session);
    notifyListeners();
  }

  Future<void> nextSet() => _serialized(_nextSet);

  Future<void> _nextSet() async {
    _logger.fine('Moving to next set');
    final session = _currentSession;
    if (session == null || session.status != WorkoutStatus.inProgress) {
      _logger.warning('No active session to advance set');
      return;
    }
    if (_currentExerciseIndex >= session.exercises.length) {
      _logger.warning('The session has no exercise to advance');
      return;
    }

    final currentExercise = session.exercises[_currentExerciseIndex];
    if (_currentSetIndex < currentExercise.sets.length) {
      // Mark current set as completed first
      final currentSet = currentExercise.sets[_currentSetIndex];
      if (!currentSet.isCompleted) {
        await _toggleSetCompletion(currentExercise.id, currentSet.id);
      }

      final updatedSession = _currentSession;
      if (updatedSession == null) {
        _logger.warning('Session was cleared while advancing to next set');
        return;
      }

      // Then advance to next set or exercise
      if (_currentSetIndex < currentExercise.sets.length - 1) {
        _currentSetIndex++;
      } else {
        // Move to next exercise or complete workout
        if (_currentExerciseIndex < updatedSession.exercises.length - 1) {
          _currentExerciseIndex++;
          _currentSetIndex = 0;
        } else {}
      }

      await _workoutDao.updateWorkout(updatedSession);
      await _updateNotificationIfNeeded(updatedSession);
    }
    notifyListeners();
  }

  // Added: Method to go to the previous set or exercise
  Future<void> previousSet() => _serialized(_previousSet);

  Future<void> _previousSet() async {
    _logger.fine('Moving to previous set');
    final session = _currentSession;
    if (session == null || session.status != WorkoutStatus.inProgress) {
      _logger.warning('No active session to go to previous set');
      return;
    }
    if (_currentSetIndex > 0) {
      _currentSetIndex--;
    } else {
      if (_currentExerciseIndex > 0) {
        _currentExerciseIndex--;
        final previousExercise = session.exercises[_currentExerciseIndex];
        _currentSetIndex = previousExercise.sets.isNotEmpty
            ? previousExercise.sets.length - 1
            : 0;
      }
    }
    await _workoutDao.updateWorkout(session);
    await _updateNotificationIfNeeded(session);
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
    () => _updateSet(
      exerciseId,
      setId,
      targetReps: targetReps,
      targetWeight: targetWeight,
      actualReps: actualReps,
      actualWeight: actualWeight,
      actualDurationSeconds: actualDurationSeconds,
      actualDifficulty: actualDifficulty,
      isCompleted: isCompleted,
      cleared: cleared,
    ),
  );

  Future<void> _updateSet(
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
  }) async {
    _logger.fine(
      'Updating set $setId in exercise $exerciseId with: targetReps=$targetReps, targetWeight=$targetWeight, actualReps=$actualReps, actualWeight=$actualWeight, actualDurationSeconds=$actualDurationSeconds, actualDifficulty=$actualDifficulty, isCompleted=$isCompleted',
    );
    final session = _currentSession;
    if (session == null) {
      _logger.warning('No active session to update set');
      return;
    }

    final exerciseIdx = session.exercises.indexWhere((e) => e.id == exerciseId);
    if (exerciseIdx == -1) {
      _logger.warning('Exercise with id $exerciseId not found');
      return;
    }

    final exercise = session.exercises[exerciseIdx];
    final setIdx = exercise.sets.indexWhere((s) => s.id == setId);
    if (setIdx == -1) {
      _logger.warning('Set with id $setId not found');
      return;
    }

    _currentExerciseIndex = exerciseIdx;
    _currentSetIndex = setIdx;

    final currentSet = exercise.sets[setIdx];
    final edited = currentSet.copyWith(
      targetReps: targetReps ?? currentSet.targetReps,
      targetWeight: targetWeight ?? currentSet.targetWeight,
      actualReps: actualReps ?? currentSet.actualReps,
      actualWeight: actualWeight ?? currentSet.actualWeight,
      actualDurationSeconds:
          actualDurationSeconds ?? currentSet.actualDurationSeconds,
      actualDifficulty: actualDifficulty ?? currentSet.actualDifficulty,
      isCompleted: isCompleted ?? currentSet.isCompleted,
    );
    final updatedSet = _withoutValues(edited, cleared);

    _logger.finer(
      'Set ${updatedSet.id} updated from ${currentSet.toMap()} to ${updatedSet.toMap()}',
    );

    // Update the set in the database
    await _workoutSetDao.updateWorkoutSet(updatedSet);

    final updatedSets = List<WorkoutSet>.from(exercise.sets);
    updatedSets[setIdx] = updatedSet;

    final updatedExercise = exercise.copyWith(sets: updatedSets);
    final updatedExercises = List<WorkoutExercise>.from(session.exercises);
    updatedExercises[exerciseIdx] = updatedExercise;

    final updatedSession = session.copyWith(exercises: updatedExercises);
    _currentSession = updatedSession;
    await _workoutDao.updateWorkout(updatedSession);
    await _updateNotificationIfNeeded(updatedSession);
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
      _serialized(() => _toggleSetCompletion(exerciseId, setId));

  Future<void> _toggleSetCompletion(String exerciseId, String setId) async {
    _logger.fine('Toggling completion for set $setId in exercise $exerciseId');
    final session = _currentSession;
    if (session == null) {
      _logger.warning('No active session to toggle set completion');
      return;
    }

    final exerciseIdx = session.exercises.indexWhere((e) => e.id == exerciseId);
    if (exerciseIdx == -1) {
      _logger.warning('Exercise with id $exerciseId not found');
      return;
    }

    final exercise = session.exercises[exerciseIdx];
    final setIdx = exercise.sets.indexWhere((s) => s.id == setId);
    if (setIdx == -1) {
      _logger.warning('Set with id $setId not found');
      return;
    }

    _currentExerciseIndex = exerciseIdx;
    _currentSetIndex = setIdx;

    final currentSet = exercise.sets[setIdx];
    final updatedSet = currentSet.isCompleted
        ? currentSet.copyWith(isCompleted: false)
        : _completedWithGoals(currentSet);

    // Update the set in the database
    await _workoutSetDao.updateWorkoutSet(updatedSet);

    final updatedSets = List<WorkoutSet>.from(exercise.sets);
    updatedSets[setIdx] = updatedSet;

    final updatedExercise = exercise.copyWith(sets: updatedSets);
    final updatedExercises = List<WorkoutExercise>.from(session.exercises);
    updatedExercises[exerciseIdx] = updatedExercise;

    final updatedSession = session.copyWith(exercises: updatedExercises);
    _currentSession = updatedSession;
    await _workoutDao.updateWorkout(updatedSession);
    await _updateNotificationIfNeeded(updatedSession);
    notifyListeners();
  }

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
    _logger.info('Completing workout session: ${_currentSession?.id}');
    final session = _currentSession;
    if (session == null) {
      _logger.severe('No active workout session to complete');
      throw Exception('No active workout session');
    }

    final now = DateTime.now();
    final startTime = session.startedAt ?? now;

    final effectiveDuration =
        durationOverride ?? _roundUpToMinute(now.difference(startTime));

    _logger.fine(
      'Completing workout: start=$startTime, '
      '${durationOverride != null ? 'override=${durationOverride.inMinutes}m' : 'rounded=${effectiveDuration.inMinutes}m'}',
    );

    final endTime = startTime.add(effectiveDuration);
    _logger.fine('Computed endTime: $endTime');

    final completedSession = session.copyWith(
      status: WorkoutStatus.completed,
      completedAt: endTime,
      notes: notes,
      mood: mood,
    );

    await _workoutDao.updateWorkout(completedSession);
    _logger.fine('Saved completed session to database');

    final achievements = await _achievementService.evaluateForWorkout(
      completedSession,
      history: WorkoutService.instance.workouts,
      earnedAt: endTime,
    );
    await _workoutAchievementDao.replaceAchievementsForWorkout(
      completedSession.id,
      achievements,
    );
    _logger.fine('Saved ${achievements.length} workout achievements');

    if (postWorkoutWeight != null) {
      await _recordWeightEntry(postWorkoutWeight, endTime);
      _logger.fine('Recorded post-workout weight entry');
    }

    await WorkoutService.instance.loadData();
    await InsightFeedService.instance.invalidateCache();

    await _notificationService.stopService();
    await _clearActiveSession();
    _logger.info('Workout session completed and cleared');
    return completedSession.copyWith(achievements: achievements);
  }

  Future<void> clearActiveSession({bool deleteFromDb = false}) =>
      _serialized(() => _clearActiveSession(deleteFromDb: deleteFromDb));

  Future<void> _clearActiveSession({bool deleteFromDb = false}) async {
    _logger.info('Clearing active session. Delete from DB: $deleteFromDb');
    final session = _currentSession;
    if (deleteFromDb && session != null) {
      final workoutId = session.id;
      _logger.info(
        'Deleting workout and all associated data from database: $workoutId',
      );

      // Re-fetch the workout and its children from the DB to ensure we have the complete data to delete.
      // This avoids issues with stale in-memory state.
      final exercisesToDelete = await _workoutExerciseDao
          .getWorkoutExercisesByWorkoutId(workoutId);

      for (final exercise in exercisesToDelete) {
        _logger.info('Deleting data for exercise: ${exercise.id}');
        // Fetch sets for this specific exercise before deleting them.
        final setsToDelete = await _workoutSetDao
            .getWorkoutSetsByWorkoutExerciseId(exercise.id);
        for (final set in setsToDelete) {
          _logger.fine('Deleting set: ${set.id}');
          await _workoutSetDao.deleteWorkoutSet(set.id);
        }
        _logger.fine('Deleting exercise: ${exercise.id}');
        await _workoutExerciseDao.deleteWorkoutExercise(exercise.id);
      }

      await _workoutAchievementDao.deleteAchievementsByWorkoutId(workoutId);

      // Finally, delete the main workout record.
      _logger.info('Deleting workout record: $workoutId');
      await _workoutDao.deleteWorkout(workoutId);
      _logger.info(
        'Workout deletion process complete for workout ID: $workoutId',
      );
    }

    _currentSession = null;
    _currentExerciseIndex = 0;
    _currentSetIndex = 0;
    await _notificationService.stopService();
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

  String formatWeight(double weight) {
    return weight.toStringAsFixed(1);
  }
}
