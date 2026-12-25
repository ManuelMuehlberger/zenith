import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../domain/exercise.dart';
import '../domain/history.dart';
import '../domain/plan.dart';
import '../domain/stores.dart';
import '../models/workout.dart';
import '../models/workout_set.dart';
import '../services/workout_service.dart';
import 'exercise_store.dart';
import 'serial_queue.dart';
import 'session_mapping.dart';

/// The completed workouts on top of [WorkoutService]. Exercises are described
/// as they are now, deleted ones too.
// policy: allow-public-api the HistoryStore of the real app.
class StoredHistoryStore extends ChangeNotifier implements HistoryStore {
  StoredHistoryStore({required this.exercises, WorkoutService? service})
    : _service = service ?? WorkoutService.instance {
    _service.addListener(notifyListeners);
    exercises.edits.addListener(notifyListeners);
  }

  final StoredExerciseStore exercises;
  final WorkoutService _service;
  final SerialQueue _queue = SerialQueue();

  (List<Workout>, Object)? _mapped;
  List<PastWorkout> _workouts = const [];

  Future<void> load() => _service.reload();

  @override
  List<PastWorkout> get workouts {
    final source = (_service.workouts, exercises.version);
    if (source == _mapped) return _workouts;
    _mapped = source;
    final past = [
      for (final workout in _service.workouts)
        if (workout.status == WorkoutStatus.completed) ?_pastOf(workout),
    ];
    past.sort((a, b) {
      final newestFirst = b.startedAt.compareTo(a.startedAt);
      return newestFirst != 0 ? newestFirst : a.id.compareTo(b.id);
    });
    return _workouts = List.unmodifiable(past);
  }

  /// Null for a workout without any time, which no screen can place.
  PastWorkout? _pastOf(Workout workout) {
    final start = workout.startedAt ?? workout.completedAt;
    if (start == null) return null;
    final seconds = workout.completedAt?.difference(start).inSeconds ?? 0;
    return pastWorkoutOf(
      workout.copyWith(
        startedAt: start,
        exercises: [
          for (final exercise in workout.exercises)
            exercise.copyWith(
              exerciseDetail: exercises.modelOf(exercise.exerciseSlug),
            ),
        ],
      ),
      minutes: seconds <= 0 ? 0 : (seconds / 60).ceil(),
    );
  }

  PastWorkout _workout(String id) => workouts.firstWhere(
    (workout) => workout.id == id,
    orElse: () => throw StateError('Workout not found: $id'),
  );

  @override
  Future<void> correctSets(
    String workoutId,
    String pastExerciseId,
    List<SetEntry> sets,
  ) => _queue.run(() {
    final exercise = _workout(
      workoutId,
    ).exercises.firstWhere((e) => e.id == pastExerciseId);
    return _service.changeSets(
      workoutId,
      pastExerciseId,
      (stored) => _corrected(
        stored,
        sets,
        isCardio: exercise.exercise.kind == ExerciseKind.cardio,
      ),
    );
  });

  /// The logged sets become [entries] in their order. Sets that were never
  /// logged stay as they are.
  List<WorkoutSet> _corrected(
    List<WorkoutSet> stored,
    List<SetEntry> entries, {
    required bool isCardio,
  }) {
    final result = <WorkoutSet>[];
    var used = 0;
    var end = 0;
    for (final set in stored) {
      if (!set.isCompleted) {
        result.add(set);
      } else if (used < entries.length) {
        result.add(_withEntry(set, entries[used++], isCardio: isCardio));
        end = result.length;
      }
    }
    final last = stored.lastWhere((set) => set.isCompleted);
    result.insertAll(end, [
      for (final entry in entries.skip(used))
        _logged(
          last.copyWith(id: const Uuid().v4()),
          entry,
          isCardio: isCardio,
        ),
    ]);
    return result;
  }

  /// An untouched set is not written again.
  WorkoutSet _withEntry(
    WorkoutSet set,
    SetEntry entry, {
    required bool isCardio,
  }) {
    final old = loggedEntryOf(set);
    final same =
        old.reps == entry.reps &&
        old.kg == entry.kg &&
        old.seconds == entry.seconds &&
        old.level == entry.level &&
        old.kind == entry.kind;
    return same ? set : _logged(set, entry, isCardio: isCardio);
  }

  WorkoutSet _logged(WorkoutSet set, SetEntry entry, {required bool isCardio}) {
    final values = setValuesOf(entry, isCardio: isCardio);
    return set.copyWith(
      actualReps: values.reps,
      actualWeight: values.weight,
      actualDurationSeconds: values.durationSeconds,
      actualDifficulty: values.difficulty,
      kind: entry.kind,
    );
  }

  @override
  Future<void> saveMood(String workoutId, {int? mood, String note = ''}) =>
      _queue.run(() => _service.saveMood(workoutId, mood: mood, note: note));

  @override
  Future<void> saveMinutes(String workoutId, int minutes) =>
      _queue.run(() async {
        // The end can have seconds, which show as a full minute.
        if (_workout(workoutId).minutes == minutes) return;
        await _service.saveMinutes(workoutId, minutes);
      });

  @override
  Future<Undo> delete(String workoutId) => _queue.run(() async {
    _workout(workoutId);
    final restore = await _service.deleteWithUndo(workoutId);
    return () => _queue.run(restore);
  });

  @override
  void dispose() {
    _service.removeListener(notifyListeners);
    exercises.edits.removeListener(notifyListeners);
    super.dispose();
  }
}
