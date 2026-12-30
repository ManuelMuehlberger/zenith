import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';
import 'package:uuid/uuid.dart';
import '../domain/set_kind.dart';
import '../domain/set_start.dart';
import '../domain/weight_way.dart';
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
  SetKind kind,
});

/// What a set was logged with. Cardio has a duration and a difficulty.
// policy: allow-public-api input of logging a set.
typedef SetValues = ({
  int? reps,
  double? weight,
  int? durationSeconds,
  int? difficulty,
});

/// What a set of the running workout starts with, from last time.
// policy: allow-public-api input of prefilling an exercise.
typedef SetPrefill = ({int reps, double weight});

/// Where a removed exercise was, so that it can be put back.
// policy: allow-public-api what removing an exercise can be undone with.
typedef RemovedExercise = ({
  String sessionId,
  WorkoutExercise exercise,
  int index,
  bool wasCurrent,
});

/// Where a removed set was, so that it can be put back.
// policy: allow-public-api what removing a set can be undone with.
typedef RemovedSet = ({
  String sessionId,
  String exerciseId,
  WorkoutSet set,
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
      weightWay: templateExercise.weightWay,
      topReps: templateExercise.topReps,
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
          kind: s.kind,
          startReps: s.startReps,
          startWeight: s.startWeight,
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
            folderId: template.folderId,
            notes: template.notes,
            coverStyle: template.coverStyle,
            coverColor: template.coverColor,
            coverImage: template.coverImage,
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
    // Warm-ups are not counted, but they would be lost all the same.
    if (replaced != null &&
        replaced.exercises.any((e) => e.sets.any((s) => s.isCompleted))) {
      throw const WorkoutInProgressException();
    }

    await _workoutDao.saveWithExercises(session);
    final started = await _withStoredCover(session);
    if (replaced != null) {
      await _workoutDao.deleteWorkout(replaced.id);
    }
    _currentSession = started;
    _currentExerciseIndex = 0;
    _currentSetIndex = 0;
    _logger.info('Started session ${started.id}');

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

  /// Adds a normal set after the last normal one, before a wind-down. With
  /// [takeOverLoggedWeight] it plans the weight that one was logged with.
  /// One more set of [kind]. [start] is what a warm-up or wind-down did last
  /// time, without it it repeats a set of the exercise. With [keepLifted] a
  /// weight that was lifted or entered is stored as entered, so that "Start
  /// lighter?" leaves it as it is.
  Future<void> addSet(
    String exerciseId, {
    bool takeOverLoggedWeight = false,
    SetKind kind = SetKind.normal,
    ({int reps, double weight})? start,
    bool keepLifted = false,
  }) => _changeExercises((exercises) {
    final index = exercises.indexWhere((e) => e.id == exerciseId);
    if (index == -1) {
      return false;
    }
    final exercise = exercises[index];
    final added = kind == SetKind.normal
        ? _newNormalSet(exercise, takeOverLoggedWeight, keepLifted)
        : _newOtherSet(exercise, kind, start, keepLifted);
    final place = placeOfAddedSet(
      [for (final set in exercise.sets) set.kind],
      kind,
      open: [for (final set in exercise.sets) !set.isCompleted],
    );
    exercises[index] = exercise.copyWith(
      sets: [...exercise.sets]..insert(place, added),
    );
    return true;
  });

  WorkoutSet _newNormalSet(
    WorkoutExercise exercise,
    bool takeOverLoggedWeight,
    bool keepLifted,
  ) {
    final like = _likeForNewSet(exercise);
    final added = _nextSetFor(exercise, like);
    if (like == null) return added;
    // After an open one it holds what was changed ahead on that one.
    if (!like.isCompleted) {
      return added.copyWith(
        changedReps: like.changedReps,
        changedWeight: like.changedWeight,
      );
    }
    final kept = added.copyWith(startReps: like.changedReps ?? added.startReps);
    // Where all were planned the same, the new one is planned so too and
    // takes over the logged weight like the others.
    return takeOverLoggedWeight && !exercise.isPlannedUniform
        ? kept.copyWith(
            targetWeight: like.actualWeight,
            startWeight: null,
            changedWeight: keepLifted ? like.actualWeight : null,
          )
        : kept;
  }

  /// A warm-up or wind-down, planned with the values it starts with.
  WorkoutSet _newOtherSet(
    WorkoutExercise exercise,
    SetKind kind,
    ({int reps, double weight})? start,
    bool keepLifted,
  ) {
    final like =
        exercise.sets.where((set) => set.kind == kind).lastOrNull ??
        _likeForNewSet(exercise);
    final done = like?.isCompleted ?? false;
    final shown = like == null || done
        ? like?.actualWeight
        : exercise.plannedWeightOf(exercise.sets.indexOf(like));
    // Not the plain weight of a set that waits.
    final own =
        like != null &&
        (done || like.changedWeight != null || shown != like.weight);
    return _nextSetFor(exercise, like).copyWith(
      changedWeight: keepLifted && start == null && own ? shown : null,
      kind: kind,
      targetReps:
          start?.reps ??
          (done ? like?.actualReps : like?.changedReps ?? like?.reps),
      targetWeight: start?.weight ?? shown,
      startReps: null,
      startWeight: null,
    );
  }

  /// Takes a set out of an exercise that has another one, without [setId] the
  /// last open one. An open exercise that is done with it gives way to the next
  /// unfinished one.
  Future<RemovedSet?> removeSet(String exerciseId, {String? setId}) =>
      _serialized(() async {
        final index = _indexOf(exerciseId);
        if (index == -1) {
          return null;
        }
        final exercise = _currentSession!.exercises[index];
        final at = exercise.sets.lastIndexWhere(
          (set) => setId == null ? !set.isCompleted : set.id == setId,
        );
        if (at == -1 || exercise.sets.length < 2) {
          return null;
        }
        final currentId = _currentExercise?.id;
        final sets = [...exercise.sets];
        final removed = (
          sessionId: _currentSession!.id,
          exerciseId: exerciseId,
          set: sets.removeAt(at),
          index: at,
          wasCurrent: currentId == exerciseId,
        );
        final exercises = [..._currentSession!.exercises]
          ..[index] = exercise.copyWith(sets: sets);
        final finished =
            !removed.set.isCompleted && !_hasOpenSet(exercises[index]);
        final next = removed.wasCurrent && finished
            ? _nextUnfinished(exercises, index)
            : null;
        await _saveExercises(
          exercises,
          next == null ? currentId : exercises[next].id,
        );
        return removed;
      });

  /// Puts a removed set back, if its exercise is still there.
  Future<void> restoreSet(RemovedSet removed) => _serialized(() async {
    final index = _indexOf(removed.exerciseId);
    if (index == -1 || _currentSession!.id != removed.sessionId) {
      return;
    }
    final exercise = _currentSession!.exercises[index];
    if (exercise.sets.any((set) => set.id == removed.set.id)) {
      return;
    }
    final sets = [...exercise.sets];
    sets.insert(removed.index.clamp(0, sets.length), removed.set);
    final exercises = [..._currentSession!.exercises]
      ..[index] = exercise.copyWith(sets: sets);
    await _saveExercises(
      exercises,
      removed.wasCurrent ? removed.exerciseId : _currentExercise?.id,
    );
  });

  /// Stores what was entered ahead for a set that is not logged. Without
  /// [weight] or [reps] that one stays as it is.
  Future<void> changeSet(
    String exerciseId,
    String setId, {
    double? weight,
    int? reps,
  }) => _serialized(() async {
    final exerciseIndex = _indexOf(exerciseId);
    if (exerciseIndex == -1) {
      return;
    }
    final sets = _currentSession!.exercises[exerciseIndex].sets;
    final setIndex = sets.indexWhere((set) => set.id == setId);
    if (setIndex == -1 || sets[setIndex].isCompleted) {
      _logger.warning('Set $setId is not an open set');
      return;
    }
    await _storeSet(
      exerciseIndex,
      setIndex,
      sets[setIndex].copyWith(
        changedWeight: weight ?? sets[setIndex].changedWeight,
        changedReps: reps ?? sets[setIndex].changedReps,
      ),
    );
    notifyListeners();
  });

  /// Changes the kind of a set, logged or not. It stays where it is and keeps
  /// its values.
  Future<void> setKind(String exerciseId, String setId, SetKind kind) =>
      _serialized(() async {
        final exerciseIndex = _indexOf(exerciseId);
        if (exerciseIndex == -1) {
          return;
        }
        final sets = _currentSession!.exercises[exerciseIndex].sets;
        final setIndex = sets.indexWhere((set) => set.id == setId);
        if (setIndex == -1 || sets[setIndex].kind == kind) {
          return;
        }
        await _storeSet(
          exerciseIndex,
          setIndex,
          sets[setIndex].copyWith(kind: kind),
        );
        notifyListeners();
      });

  /// Opens an exercise at its first open set.
  Future<void> selectExercise(String exerciseId) => _serialized(() async {
    final index = _indexOf(exerciseId);
    if (index == -1) {
      return;
    }
    _focus(_currentSession!.exercises, index);
    notifyListeners();
  });

  /// Logs the set [setId], without it the first open set of the exercise. After
  /// its last set the next unfinished exercise is opened.
  ///
  /// Returns null if that set is not open (anymore), else the logged set and
  /// whether any set of the workout is still open.
  Future<({WorkoutSet set, bool hasOpenSets})?> logSet(
    String exerciseId,
    SetValues values, {
    String? setId,
  }) => _serialized(() async {
    final exerciseIndex = _indexOf(exerciseId);
    if (exerciseIndex == -1) {
      _logger.warning('Exercise $exerciseId is not in the active session');
      return null;
    }
    final sets = _currentSession!.exercises[exerciseIndex].sets;
    final setIndex = sets.indexWhere(
      (set) => !set.isCompleted && (setId == null || set.id == setId),
    );
    if (setIndex == -1) {
      _logger.warning('Exercise $exerciseId has no such open set');
      return null;
    }
    final logged = _withLogged(sets[setIndex], values);
    final exercises = await _storeSet(exerciseIndex, setIndex, logged);

    var next = exerciseIndex;
    if (!_hasOpenSet(exercises[exerciseIndex])) {
      next = _nextUnfinished(exercises, exerciseIndex) ?? exerciseIndex;
    }
    _focus(exercises, next);
    notifyListeners();
    return (set: logged, hasOpenSets: exercises.any(_hasOpenSet));
  });

  /// Changes a logged set. The open exercise stays as it is.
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
        await _storeSet(
          exerciseIndex,
          setIndex,
          _withLogged(sets[setIndex], values),
        );
        notifyListeners();
      });

  WorkoutSet _withLogged(WorkoutSet set, SetValues values) => set.copyWith(
    actualReps: values.reps,
    actualWeight: values.weight,
    actualDurationSeconds: values.durationSeconds,
    actualDifficulty: values.difficulty,
    isCompleted: true,
  );

  Future<List<WorkoutExercise>> _storeSet(
    int exerciseIndex,
    int setIndex,
    WorkoutSet changed,
  ) async {
    final session = _currentSession!;
    final exercise = session.exercises[exerciseIndex];
    final sets = [...exercise.sets]..[setIndex] = changed;
    await _workoutSetDao.updateAll([changed]);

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
              kind: target.kind,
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

  /// Says how the weight of an exercise goes on, and what its sets start with
  /// in place of what is planned. [starts] is in the order of its sets, with
  /// null where a set starts as planned.
  Future<void> prefill(
    String exerciseId, {
    required WeightWay way,
    required int? topReps,
    required List<SetPrefill?> starts,
  }) => _changeExercises((exercises) {
    final index = exercises.indexWhere((e) => e.id == exerciseId);
    if (index == -1) {
      return false;
    }
    final exercise = exercises[index];
    exercises[index] = exercise.copyWith(
      weightWay: way,
      topReps: topReps,
      sets: [
        for (final (i, set) in exercise.sets.indexed)
          set.copyWith(
            startReps: starts.elementAtOrNull(i)?.reps,
            startWeight: starts.elementAtOrNull(i)?.weight,
          ),
      ],
    );
    return true;
  });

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

  /// Moves an unfinished exercise to the place [to]. Finished ones are listed
  /// above it. Moved above the current exercise, it becomes the current one.
  Future<void> moveExercise(String exerciseId, int to) => _serialized(() async {
    final index = _indexOf(exerciseId);
    if (index == -1) {
      return;
    }
    final all = _currentSession!.exercises;
    final moved = all[index];
    if (!_hasOpenSet(moved)) {
      return;
    }
    final currentId = _currentExercise?.id;
    final done = [
      for (final exercise in all)
        if (!_hasOpenSet(exercise)) exercise,
    ];
    final exercises = [
      ...done,
      for (final exercise in all)
        if (_hasOpenSet(exercise) && exercise.id != exerciseId) exercise,
    ];
    final place = to.clamp(done.length, exercises.length);
    exercises.insert(place, moved);
    final current = exercises.indexWhere((e) => e.id == currentId);
    await _saveExercises(exercises, place < current ? exerciseId : currentId);
  });

  /// Reads the exercises of the running workout again, after one was changed.
  Future<void> refreshExerciseDetails() => _serialized(() async {
    final session = _currentSession;
    if (session == null) {
      return;
    }
    final exercises = [...session.exercises];
    await enrichExercisesWithDetails(exercises);
    _currentSession = session.copyWith(exercises: exercises);
    notifyListeners();
  });

  /// For each of [slugs] the logged sets of last time, see [pickLast]: of a
  /// completed workout started from [templateId] if there is one.
  Future<Map<String, List<WorkoutSet>>> lastLoggedSets(
    Set<String> slugs, {
    String? templateId,
  }) async {
    final completed = await _workoutDao.getWorkoutsByStatus(
      WorkoutStatus.completed,
    );
    final epoch = DateTime.fromMillisecondsSinceEpoch(0);
    final workouts = {for (final workout in completed) workout.id: workout};
    DateTime startedAt(WorkoutExercise exercise) =>
        workouts[exercise.workoutId]!.startedAt ?? epoch;
    final exercises = [
      for (final exercise in await _workoutExerciseDao.getWhereIn(
        'exerciseSlug',
        slugs.toList(),
      ))
        if (workouts.containsKey(exercise.workoutId)) exercise,
    ];
    exercises.sort((a, b) {
      final newestFirst = startedAt(b).compareTo(startedAt(a));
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

    // By slug and then workout, newest first.
    final bySlug = <String, Map<String, List<WorkoutSet>>>{};
    for (final exercise in exercises) {
      (bySlug[exercise.exerciseSlug] ??= {})
          .putIfAbsent(exercise.workoutId!, () => [])
          .addAll(loggedByExercise[exercise.id] ?? const []);
    }
    final last = <String, List<WorkoutSet>>{};
    for (final MapEntry(key: slug, value: done) in bySlug.entries) {
      final picked = pickLastOf(
        done.entries,
        samePlan: (entry) =>
            templateId != null && workouts[entry.key]!.templateId == templateId,
        isMeasured: (entry) => entry.value.any((set) => set.kind.isMeasured),
        isEmpty: (entry) => entry.value.isEmpty,
      );
      if (picked != null) last[slug] = picked.value;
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

  /// The last normal set, else the last one.
  WorkoutSet? _likeForNewSet(WorkoutExercise exercise) =>
      exercise.sets.where((set) => set.kind.isMeasured).lastOrNull ??
      exercise.sets.lastOrNull;

  /// A normal set that repeats the goal and the values of [last].
  WorkoutSet _nextSetFor(WorkoutExercise exercise, WorkoutSet? last) {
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
      startReps: last?.startReps,
      startWeight: last?.startWeight,
      actualReps: last?.actualReps ?? (isCardio || hasGoal ? null : 10),
      actualWeight: last?.actualWeight,
      actualDurationSeconds:
          last?.actualDurationSeconds ?? (isCardio && !hasGoal ? 600 : null),
      actualDifficulty: last?.actualDifficulty,
    );
  }

  Future<void> _saveSession(Workout session) async {
    final numbered = _withPositions(session);
    await _workoutDao.saveWithExercises(numbered);
    _currentSession = numbered;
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
    notifyListeners();
  }
}
