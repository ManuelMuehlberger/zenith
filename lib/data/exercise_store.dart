import 'dart:io';

import 'package:flutter/foundation.dart';

import '../domain/exercise.dart';
import '../domain/muscle.dart';
import '../domain/similarity.dart';
import '../domain/stores.dart';
import '../models/exercise.dart';
import '../models/workout.dart';
import '../services/exercise_service.dart';
import '../services/exercise_switch_service.dart';
import '../services/workout_service.dart';
import 'exercise_drafts.dart';
import 'exercise_mapping.dart';
import 'exercise_pictures.dart';
import 'exercise_search.dart';
import 'serial_queue.dart';

class _Edits extends ChangeNotifier {
  void report() => notifyListeners();
}

/// The exercises on top of [ExerciseService], most used first.
// policy: allow-public-api the ExerciseStore of the real app.
class StoredExerciseStore extends ChangeNotifier implements ExerciseStore {
  StoredExerciseStore({
    ExerciseService? service,
    WorkoutService? workouts,
    DateTime Function() now = DateTime.now,
  }) : _service = service ?? ExerciseService.instance,
       _workouts = workouts ?? WorkoutService.instance,
       _now = now {
    // The order depends on how often each was done.
    _workouts.addListener(notifyListeners);
  }

  final ExerciseService _service;
  final WorkoutService _workouts;
  final DateTime Function() _now;
  final _switches = ExerciseSwitchService.instance;
  final SerialQueue _queue = SerialQueue();
  final ExercisePictures _pictures = ExercisePictures();
  final _Edits _edits = _Edits();

  List<Exercise>? _mappedModels;
  Map<String, Exercise> _models = const {};
  Map<String, ExerciseInfo> _infos = const {};

  List<Exercise>? _sortedModels;
  List<Workout>? _sortedWorkouts;
  List<ExerciseInfo> _all = const [];

  /// Runs a write that also changes plans. The plan store puts it in its queue
  /// and reads the plans again.
  Future<void> Function(Future<void> Function() write) writePlans = (write) =>
      write();

  /// Tells of created, changed and deleted exercises only.
  Listenable get edits => _edits;

  /// Changes whenever an exercise changes.
  Object get version => _service.allExercises;

  Future<void> load() async {
    await _pictures.open();
    await _service.reload();
    await _switches.load();
    _changed();
  }

  /// Deleted ones keep theirs, as they can be brought back.
  Iterable<String> get _usedImages => _service.allExercises.map((e) => e.image);

  void _map() {
    final models = _service.allExercises;
    if (identical(models, _mappedModels)) return;
    _mappedModels = models;
    _models = {for (final model in models) model.slug: model};
    _infos = {
      for (final model in models)
        model.slug: exerciseInfoOf(model, pictureOf: _pictures.shown),
    };
  }

  /// The stored exercise, also a deleted one.
  Exercise? modelOf(String id) {
    _map();
    return _models[id];
  }

  /// Also describes deleted exercises, which past workouts refer to.
  ExerciseInfo? infoOf(String id) {
    _map();
    return _infos[id];
  }

  @override
  List<ExerciseInfo> get all {
    _map();
    final workouts = _workouts.workouts;
    if (identical(_mappedModels, _sortedModels) &&
        identical(workouts, _sortedWorkouts)) {
      return _all;
    }
    _sortedModels = _mappedModels;
    _sortedWorkouts = workouts;
    final uses = _uses(workouts);
    final shown = [
      for (final model in _mappedModels!)
        if (!model.isArchived) _infos[model.slug]!,
    ];
    shown.sort((a, b) {
      final byUse = (uses[b.id] ?? 0).compareTo(uses[a.id] ?? 0);
      return byUse != 0 ? byUse : a.name.compareTo(b.name);
    });
    return _all = List.unmodifiable(shown);
  }

  /// In how many completed workouts each exercise was.
  Map<String, int> _uses(List<Workout> workouts) {
    final uses = <String, int>{};
    for (final workout in workouts) {
      if (workout.status != WorkoutStatus.completed) continue;
      for (final slug in {
        for (final exercise in workout.exercises) exercise.exerciseSlug,
      }) {
        uses[slug] = (uses[slug] ?? 0) + 1;
      }
    }
    return uses;
  }

  @override
  ExerciseInfo? byId(String id) =>
      (modelOf(id)?.isArchived ?? true) ? null : _infos[id];

  @override
  List<ExerciseInfo> search(
    String text, {
    Equipment? equipment,
    Muscle? muscle,
    bool cardioOnly = false,
  }) => searchExercises(
    all.where(
      (e) =>
          (equipment == null || e.equipment == equipment) &&
          (muscle == null || e.main == muscle) &&
          (!cardioOnly || e.kind == ExerciseKind.cardio),
    ),
    text,
  );

  @override
  List<ExerciseInfo> closestTo(String id) {
    final exercise = infoOf(id);
    if (exercise == null) return const [];
    return rankedBySimilarity(
      exercise,
      all,
      now: _now(),
      switches: _switches.switches,
      uses: _habits(_workouts.workouts),
    );
  }

  Map<String, ExerciseUse> _habits(List<Workout> workouts) {
    final habits = <String, ExerciseUse>{};
    for (final workout in workouts) {
      final at = workout.startedAt;
      if (workout.status != WorkoutStatus.completed || at == null) continue;
      for (final slug in {
        for (final exercise in workout.exercises) exercise.exerciseSlug,
      }) {
        final old = habits[slug];
        habits[slug] = (
          count: (old?.count ?? 0) + 1,
          last: old == null || at.isAfter(old.last) ? at : old.last,
        );
      }
    }
    return habits;
  }

  @override
  bool isNameTaken(String name) {
    final wanted = name.trim().toLowerCase();
    return all.any((e) => e.name.toLowerCase() == wanted);
  }

  @override
  Future<ExerciseInfo> create(OwnExerciseDraft draft) => _queue.run(() async {
    final picked = draft.imagePath;
    final image = picked == null ? '' : await _pictures.keep(picked);
    final created = await _keptOrRemoved(
      image,
      () => createFromDraft(_service, draft, image: image),
    );
    _changed();
    return infoOf(created.slug)!;
  });

  @override
  Future<void> update(String id, OwnExerciseDraft draft) =>
      _queue.run(() async {
        final original = _ownModel(id);
        final picked = draft.imagePath;
        // An unchanged picture keeps what is stored, which can be more.
        final image = picked == _pictures.shown(original.image)
            ? original.image
            : picked == null
            ? ''
            : await _pictures.keep(picked);
        final added = image == original.image ? '' : image;
        await _keptOrRemoved(
          added,
          () => updateFromDraft(_service, original, draft, image: image),
        );
        if (image != original.image) {
          await _pictures.remove([original.image], used: _usedImages);
        }
        _changed();
      });

  /// Runs [write]. The copy it was to store is removed if it fails.
  Future<T> _keptOrRemoved<T>(String copy, Future<T> Function() write) async {
    try {
      return await write();
    } catch (_) {
      await _pictures.remove([copy]);
      rethrow;
    }
  }

  @override
  Undo restorerOf(String id) {
    final before = _ownModel(id);
    // A replaced picture is deleted, so it is held here.
    final path = _pictures.shown(before.image);
    final picture = path == null ? null : File(path).readAsBytesSync();
    return () => _queue.run(() async {
      final replaced = _ownModel(id).image;
      if (path != null && !File(path).existsSync()) {
        await File(path).writeAsBytes(picture!, flush: true);
      }
      await _service.putBackCustomExercise(before);
      if (replaced != before.image) {
        await _pictures.remove([replaced], used: _usedImages);
      }
      _changed();
    });
  }

  @override
  Future<Undo> delete(String id) => _queue.run(() async {
    final model = _ownModel(id);
    late final Undo back;
    await writePlans(() async {
      back = await _service.deleteCustomExercise(model);
    });
    _changed();
    return () => _queue.run(() async {
      await writePlans(back);
      _changed();
    });
  });

  @override
  List<ExerciseInfo> get deleted {
    _map();
    return [
      for (final model in _mappedModels!)
        if (model.isCustom && model.isArchived) _infos[model.slug]!,
    ];
  }

  @override
  Future<void> bringBack(String id) => _queue.run(() async {
    await _service.restoreCustomExercise(_ownModel(id).slug);
    _changed();
  });

  @override
  Future<void> setLoadsPlates(String id, bool value) => _queue.run(() async {
    await _service.setLoadsPlates(id, value);
    _changed();
  });

  Exercise _ownModel(String id) {
    final model = modelOf(id);
    if (model == null || !model.isCustom) {
      throw ArgumentError.value(id, 'id', 'not an own exercise');
    }
    return model;
  }

  void _changed() {
    _edits.report();
    notifyListeners();
  }

  @override
  void dispose() {
    _workouts.removeListener(notifyListeners);
    _edits.dispose();
    super.dispose();
  }
}
