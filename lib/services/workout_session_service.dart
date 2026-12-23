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

/// The planned values of one set of an exercise that joins a running workout.
// policy: allow-public-api input of the running workout changes.
typedef SetTarget = ({
  int? reps,
  double? weight,
  int? restSeconds,
  int? durationSeconds,
  int? difficulty,
});

/// What a set was logged with. Cardio has a duration and a difficulty.
// policy: allow-public-api input of logging a set.
typedef SetValues = ({
  int? reps,
  double? weight,
  int? durationSeconds,
  int? difficulty,
});

/// Where a removed exercise was, so that it can be put back.
// policy: allow-public-api what removing an exercise can be undone with.
typedef RemovedExercise = ({
  String sessionId,
  WorkoutExercise exercise,
  int index,
  bool wasCurrent,
});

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

  /// Tells the time of starts and ends.
  DateTime Function() clock = DateTime.now;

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

  /// Like [loadActiveSession], but throws if the running workout cannot be read,
  /// so that it is not taken for gone.
  Future<void> reloadActiveSession() => _serialized(_readActiveSession);

  Future<void> _loadActiveSession() async {
    try {
      await _readActiveSession();
    } catch (e, stackTrace) {
      _logger.severe('Failed to load active session', e, stackTrace);
      await _clearActiveSession();
    }
  }

  Future<void> _readActiveSession() async {
    final session = await _readNewestSession();
    _currentSession = session;
    _moveToFirstOpenSet();
    _logger.info('Active session: ${session?.id ?? 'none'}');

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
  Future<Workout> startWorkout(Workout template, {bool onlyIfIdle = false}) =>
      _serialized(() async {
        _requireIdle(onlyIfIdle);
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
            coverStyle: template.coverStyle,
            coverColor: template.coverColor,
            status: WorkoutStatus.inProgress,
            templateId: template.id,
            startedAt: clock(),
            exercises: exercises,
          ),
        );
      });

  /// Starts an empty workout, under the same condition as [startWorkout].
  Future<Workout> startFreeWorkout({
    String name = 'Free Workout',
    bool onlyIfIdle = false,
  }) => _serialized(() async {
    _requireIdle(onlyIfIdle);
    return _startSession(
      Workout(name: name, status: WorkoutStatus.inProgress, startedAt: clock()),
    );
  });

  void _requireIdle(bool onlyIfIdle) {
    if (onlyIfIdle && hasActiveSession) {
      throw StateError('Another workout is running.');
    }
  }

  Future<Workout> _startSession(Workout session) async {
    final replaced = hasActiveSession ? _currentSession : null;
    if (replaced != null && replaced.completedSets > 0) {
      throw const WorkoutInProgressException();
    }

    await _workoutDao.saveWithExercises(session);
    final started = await _withStoredCover(session);
    if (replaced != null) {
      await _workoutDao.deleteWorkout(replaced.id);
      await _attempt('stop the notification', _notificationService.stopService);
    }
    _currentSession = started;
    _currentExerciseIndex = 0;
    _currentSetIndex = 0;
    _logger.info('Started session ${started.id}');

    if (started.exercises.isNotEmpty) {
      await _attempt(
        'start the notification',
        () => _notificationService.startService(started, 0, 0),
      );
    }
    notifyListeners();
    return started;
  }

  /// The database gives a new workout its cover, so it is read back.
  Future<Workout> _withStoredCover(Workout session) async {
    Workout? stored;
    await _attempt('read the cover', () async {
      stored = await _workoutDao.getWorkoutById(session.id);
    });
    return session.copyWith(
      coverStyle: stored?.coverStyle,
      coverColor: stored?.coverColor,
    );
  }

  /// With [takeOverLoggedWeight] the new set plans the weight the last one was
  /// logged with.
  Future<void> addSet(String exerciseId, {bool takeOverLoggedWeight = false}) =>
      _changeExercises((exercises) {
        final index = exercises.indexWhere((e) => e.id == exerciseId);
        if (index == -1) {
          return false;
        }
        final exercise = exercises[index];
        var added = _nextSetFor(exercise);
        final last = exercise.sets.isEmpty ? null : exercise.sets.last;
        if (takeOverLoggedWeight && last != null && last.isCompleted) {
          added = added.copyWith(targetWeight: last.actualWeight);
        }
        exercises[index] = exercise.copyWith(sets: [...exercise.sets, added]);
        return true;
      });

  /// Opens an exercise at its first open set.
  Future<void> selectExercise(String exerciseId) => _serialized(() async {
    final index = _indexOf(exerciseId);
    if (index == -1) {
      return;
    }
    _focus(_currentSession!.exercises, index);
    await _updateNotification();
    notifyListeners();
  });

  /// Logs the first open set of an exercise. The open sets after it plan the
  /// same weight. After its last set the next unfinished exercise is opened.
  ///
  /// Returns null if there was no open set, else the logged set and whether any
  /// set of the workout is still open.
  Future<({WorkoutSet set, bool hasOpenSets})?> logSet(
    String exerciseId,
    SetValues values,
  ) => _serialized(() async {
    final exerciseIndex = _indexOf(exerciseId);
    if (exerciseIndex == -1) {
      _logger.warning('Exercise $exerciseId is not in the active session');
      return null;
    }
    final sets = _currentSession!.exercises[exerciseIndex].sets;
    final setIndex = sets.indexWhere((set) => !set.isCompleted);
    if (setIndex == -1) {
      _logger.warning('Exercise $exerciseId has no open set');
      return null;
    }
    final logged = _withLogged(sets[setIndex], values);
    final exercises = await _storeLogged(exerciseIndex, setIndex, logged);

    var next = exerciseIndex;
    if (!_hasOpenSet(exercises[exerciseIndex])) {
      next = _nextUnfinished(exercises, exerciseIndex) ?? exerciseIndex;
    }
    _focus(exercises, next);
    await _updateNotification();
    notifyListeners();
    return (set: logged, hasOpenSets: exercises.any(_hasOpenSet));
  });

  /// Changes a logged set. The open exercise stays as it is. The open sets take
  /// over the weight only if no later set was logged.
  Future<void> correctSet(String exerciseId, String setId, SetValues values) =>
      _serialized(() async {
        final exerciseIndex = _indexOf(exerciseId);
        if (exerciseIndex == -1) {
          return;
        }
        final sets = _currentSession!.exercises[exerciseIndex].sets;
        final setIndex = sets.indexWhere((set) => set.id == setId);
        if (setIndex == -1 || !sets[setIndex].isCompleted) {
          _logger.warning('Set $setId is not a logged set');
          return;
        }
        await _storeLogged(
          exerciseIndex,
          setIndex,
          _withLogged(sets[setIndex], values),
        );
        await _updateNotification();
        notifyListeners();
      });

  WorkoutSet _withLogged(WorkoutSet set, SetValues values) => set.copyWith(
    actualReps: values.reps,
    actualWeight: values.weight,
    actualDurationSeconds: values.durationSeconds,
    actualDifficulty: values.difficulty,
    isCompleted: true,
  );

  Future<List<WorkoutExercise>> _storeLogged(
    int exerciseIndex,
    int setIndex,
    WorkoutSet logged,
  ) async {
    final session = _currentSession!;
    final exercise = session.exercises[exerciseIndex];
    final sets = [...exercise.sets]..[setIndex] = logged;
    final changed = [logged];
    final later = sets.skip(setIndex + 1);
    if (logged.actualWeight != null && !later.any((set) => set.isCompleted)) {
      for (var i = setIndex + 1; i < sets.length; i++) {
        sets[i] = sets[i].copyWith(targetWeight: logged.actualWeight);
        changed.add(sets[i]);
      }
    }
    await _workoutSetDao.updateAll(changed);

    final exercises = [...session.exercises]
      ..[exerciseIndex] = exercise.copyWith(sets: sets);
    _currentSession = session.copyWith(exercises: exercises);
    return exercises;
  }

  int _indexOf(String exerciseId) => hasActiveSession
      ? _currentSession!.exercises.indexWhere((e) => e.id == exerciseId)
      : -1;

  bool _hasOpenSet(WorkoutExercise exercise) =>
      exercise.sets.any((set) => !set.isCompleted);

  /// The first unfinished exercise after [from], else the first one before it.
  int? _nextUnfinished(List<WorkoutExercise> exercises, int from) {
    for (var step = 1; step <= exercises.length; step++) {
      final index = (from + step) % exercises.length;
      if (_hasOpenSet(exercises[index])) {
        return index;
      }
    }
    return null;
  }

  /// Makes the exercise at [index] current, at its first open set.
  void _focus(List<WorkoutExercise> exercises, int index) {
    if (exercises.isEmpty) {
      _currentExerciseIndex = 0;
      _currentSetIndex = 0;
      return;
    }
    _currentExerciseIndex = index.clamp(0, exercises.length - 1);
    final sets = exercises[_currentExerciseIndex].sets;
    final open = sets.indexWhere((set) => !set.isCompleted);
    _currentSetIndex = open == -1 ? max(0, sets.length - 1) : open;
  }

  WorkoutExercise? get _currentExercise =>
      _currentSession?.exercises.elementAtOrNull(_currentExerciseIndex);

  Future<WorkoutExercise> _plannedExercise(
    String slug,
    List<SetTarget> targets,
  ) async {
    final id = const Uuid().v4();
    final exercises = [
      WorkoutExercise(
        id: id,
        workoutId: _currentSession!.id,
        exerciseSlug: slug,
        sets: [
          for (final (index, target) in targets.indexed)
            WorkoutSet(
              workoutExerciseId: id,
              setIndex: index,
              targetReps: target.reps,
              targetWeight: target.weight,
              targetRestSeconds: target.restSeconds,
              targetDurationSeconds: target.durationSeconds,
              targetDifficulty: target.difficulty,
            ),
        ],
      ),
    ];
    await enrichExercisesWithDetails(exercises);
    return exercises.single;
  }

  /// Saves [exercises] and opens the one with [currentId].
  Future<void> _saveExercises(
    List<WorkoutExercise> exercises,
    String? currentId,
  ) {
    final index = exercises.indexWhere((e) => e.id == currentId);
    _focus(exercises, index == -1 ? 0 : index);
    return _saveSession(_currentSession!.copyWith(exercises: exercises));
  }

  /// Adds an exercise at the end. It is opened if the current one is finished.
  Future<void> addPlannedExercise(String slug, List<SetTarget> targets) =>
      _serialized(() async {
        if (!hasActiveSession) {
          return;
        }
        final added = await _plannedExercise(slug, targets);
        final current = _currentExercise;
        final isBusy = current != null && _hasOpenSet(current);
        await _saveExercises([
          ..._currentSession!.exercises,
          added,
        ], isBusy ? current.id : added.id);
      });

  /// Puts [slug] in the place of an exercise and opens it. Logged sets stay
  /// under the old exercise; then the new one follows it. [targetsFor] gets the
  /// sets that the new exercise takes over.
  Future<void> swapExercise(
    String exerciseId,
    String slug,
    List<SetTarget> Function(List<WorkoutSet> replaced) targetsFor,
  ) => _serialized(() async {
    final index = _indexOf(exerciseId);
    if (index == -1) {
      return;
    }
    final exercises = [..._currentSession!.exercises];
    final old = exercises[index];
    final done = [
      for (final set in old.sets)
        if (set.isCompleted) set,
    ];
    final open = [
      for (final set in old.sets)
        if (!set.isCompleted) set,
    ];
    final added = await _plannedExercise(
      slug,
      targetsFor(open.isEmpty ? old.sets : open),
    );
    if (done.isEmpty) {
      exercises[index] = added;
    } else {
      exercises[index] = old.copyWith(sets: done);
      exercises.insert(index + 1, added);
    }
    await _saveExercises(exercises, added.id);
  });

  /// Removes an exercise with all its sets.
  Future<RemovedExercise?> removeExercise(String exerciseId) =>
      _serialized(() async {
        final index = _indexOf(exerciseId);
        if (index == -1) {
          return null;
        }
        final currentId = _currentExercise?.id;
        final exercises = [..._currentSession!.exercises];
        final removed = (
          sessionId: _currentSession!.id,
          exercise: exercises.removeAt(index),
          index: index,
          wasCurrent: currentId == exerciseId,
        );
        var nextId = currentId;
        if (removed.wasCurrent && exercises.isNotEmpty) {
          final next =
              _nextUnfinished(exercises, index - 1) ??
              min(index, exercises.length - 1);
          nextId = exercises[next].id;
        }
        await _saveExercises(exercises, nextId);
        return removed;
      });

  /// Puts a removed exercise back, if its workout still runs.
  Future<void> restoreExercise(RemovedExercise removed) =>
      _serialized(() async {
        if (!hasActiveSession ||
            _currentSession!.id != removed.sessionId ||
            _indexOf(removed.exercise.id) != -1) {
          return;
        }
        final currentId = removed.wasCurrent
            ? removed.exercise.id
            : _currentExercise?.id;
        final exercises = [..._currentSession!.exercises];
        exercises.insert(
          removed.index.clamp(0, exercises.length),
          removed.exercise,
        );
        await _saveExercises(exercises, currentId);
      });

  /// For each of [slugs] the logged sets of the last completed workout that had
  /// this exercise.
  Future<Map<String, List<WorkoutSet>>> lastLoggedSets(
    Set<String> slugs,
  ) async {
    final completed = await _workoutDao.getWorkoutsByStatus(
      WorkoutStatus.completed,
    );
    final epoch = DateTime.fromMillisecondsSinceEpoch(0);
    final startedAt = {
      for (final workout in completed) workout.id: workout.startedAt ?? epoch,
    };
    final exercises = [
      for (final exercise in await _workoutExerciseDao.getWhereIn(
        'exerciseSlug',
        slugs.toList(),
      ))
        if (startedAt.containsKey(exercise.workoutId)) exercise,
    ];
    exercises.sort((a, b) {
      final newestFirst = startedAt[b.workoutId]!.compareTo(
        startedAt[a.workoutId]!,
      );
      if (newestFirst != 0) return newestFirst;
      final sameWorkout = a.workoutId!.compareTo(b.workoutId!);
      if (sameWorkout != 0) return sameWorkout;
      return (a.orderIndex ?? 0).compareTo(b.orderIndex ?? 0);
    });
    final sets = await _workoutSetDao.getWorkoutSetsByWorkoutExerciseIds([
      for (final exercise in exercises) exercise.id,
    ]);
    final loggedByExercise = <String, List<WorkoutSet>>{};
    for (final set in sets.where((set) => set.isCompleted)) {
      loggedByExercise.putIfAbsent(set.workoutExerciseId, () => []).add(set);
    }

    final last = <String, List<WorkoutSet>>{};
    final sources = <String, String>{};
    for (final exercise in exercises) {
      final logged = loggedByExercise[exercise.id];
      if (logged == null) continue;
      final slug = exercise.exerciseSlug;
      if (sources.putIfAbsent(slug, () => exercise.workoutId!) ==
          exercise.workoutId) {
        last.putIfAbsent(slug, () => []).addAll(logged);
      }
    }
    return last;
  }

  /// The rest of each exercise of a stored workout, where one was planned.
  Future<Map<String, int>> restSecondsOf(String workoutId) async => {
    for (final exercise in await _workoutExerciseDao.getWithSetsByWorkoutIds([
      workoutId,
    ]))
      if (exercise.sets.firstOrNull?.targetRestSeconds case final int seconds)
        exercise.exerciseSlug: seconds,
  };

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
    bool onlyCompletedSets = false,
  }) => _serialized(
    () => _completeWorkout(
      notes: notes,
      mood: mood,
      durationOverride: durationOverride,
      postWorkoutWeight: postWorkoutWeight,
      onlyCompletedSets: onlyCompletedSets,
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
    required bool onlyCompletedSets,
  }) async {
    final session = _currentSession;
    if (session == null) {
      _logger.severe('No active workout session to complete');
      throw Exception('No active workout session');
    }

    final now = clock();
    final startTime = session.startedAt ?? now;
    final duration =
        durationOverride ?? _roundUpToMinute(now.difference(startTime));
    // The clock can move back during a workout.
    final endTime = duration.isNegative ? startTime : startTime.add(duration);
    var completed = session.copyWith(
      status: WorkoutStatus.completed,
      completedAt: endTime,
      notes: notes,
      mood: mood,
    );
    if (onlyCompletedSets) {
      completed = _withPositions(_withoutOpenSets(completed));
      await _workoutDao.saveWithExercises(completed);
    } else {
      await _workoutDao.updateWorkout(completed);
    }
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

  Workout _withoutOpenSets(Workout session) => session.copyWith(
    exercises: [
      for (final exercise in session.exercises)
        if (exercise.sets.any((set) => set.isCompleted))
          exercise.copyWith(
            sets: [
              for (final set in exercise.sets)
                if (set.isCompleted) set,
            ],
          ),
    ],
  );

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
