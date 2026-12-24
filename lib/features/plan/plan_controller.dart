import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/pick_picture.dart';
import '../../domain/cover.dart';
import '../../domain/exercise.dart';
import '../../domain/plan.dart';
import '../../domain/stores.dart';

/// What a workout without a name is called.
const unnamed = 'Workout';

/// The name of [style] as the screen says it.
String styleName(CoverStyle style) =>
    '${style.name[0].toUpperCase()}${style.name.substring(1)}';

/// An exercise that was taken out, and where it stood.
typedef RemovedExercise = ({PlannedExercise exercise, int index});

bool _sameSets(List<SetEntry> a, List<SetEntry> b) =>
    a.length == b.length &&
    a.indexed.every((e) {
      final other = b[e.$1];
      return e.$2.reps == other.reps &&
          e.$2.kg == other.kg &&
          e.$2.seconds == other.seconds &&
          e.$2.level == other.level;
    });

String _nameOf(WorkoutPlan plan) =>
    plan.name.trim().isEmpty ? unnamed : plan.name.trim();

/// Whether [a] and [b] say the same about what is only stored on "Save": the
/// name, the cover and the exercises. A folder is stored at once.
bool samePlan(WorkoutPlan a, WorkoutPlan b) =>
    _nameOf(a) == _nameOf(b) &&
    a.style == b.style &&
    a.color == b.color &&
    a.coverImage == b.coverImage &&
    a.exercises.length == b.exercises.length &&
    a.exercises.indexed.every((e) {
      final other = b.exercises[e.$1];
      return e.$2.id == other.id &&
          e.$2.exercise.id == other.exercise.id &&
          e.$2.restSeconds == other.restSeconds &&
          _sameSets(e.$2.sets, other.sets);
    });

/// The plan of [store] with [id], or null.
WorkoutPlan? storedPlan(PlanStore store, String id) {
  for (final plan in store.plans) {
    if (plan.id == id) return plan;
  }
  return null;
}

/// [plan] as it is stored: with a name, and in the folder of what is stored,
/// or for a new workout in its own one if that is still there.
WorkoutPlan planToSave(PlanStore store, WorkoutPlan plan) {
  final stored = storedPlan(store, plan.id);
  final folderId = stored != null
      ? stored.folderId
      : store.folders.any((f) => f.id == plan.folderId)
      ? plan.folderId
      : null;
  return WorkoutPlan(
    id: plan.id,
    name: _nameOf(plan),
    style: plan.style,
    color: plan.color,
    coverImage: plan.coverImage,
    exercises: plan.exercises,
    folderId: folderId,
    lastDone: plan.lastDone,
  );
}

/// The workout on the page. Changes are only stored by [save]. Until then they
/// are also kept as unsaved, so that they survive the end of the app.
class PlanController extends ChangeNotifier {
  PlanController({
    required this.store,
    required this.exercises,
    String? planId,
    String? folderId,
    this.onWriteFailed,
    this.pickImage,
  }) {
    _saved = planId == null ? null : storedPlan(store, planId);
    final kept = planId == null ? null : store.unsaved;
    _plan = kept != null && kept.id == planId
        ? _inPlace(kept)
        : _saved ?? store.draftPlan(folderId: folderId);
    nameField.text = _plan.name;
    nameField.addListener(_onName);
    store.addListener(_reload);
    // Unsaved changes that say nothing new are dropped.
    if (kept != null && !changed) unawaited(flush());
  }

  final PlanStore store;
  final ExerciseStore exercises;
  VoidCallback? onWriteFailed;

  /// Picks an own picture for the cover.
  final PickImage? pickImage;
  final nameField = TextEditingController();

  late WorkoutPlan _plan;

  /// The workout as the store has it, null for a new one.
  WorkoutPlan? _saved;

  /// The changes were discarded or the workout deleted: nothing is kept.
  var _dropped = false;
  var _disposed = false;
  Future<void> _writes = Future.value();

  WorkoutPlan get plan => _plan;
  bool get stored => _saved != null;

  /// Whether there is something to save.
  bool get changed => switch (_saved) {
    final saved? => !samePlan(_plan, saved),
    null =>
      _plan.name.trim().isNotEmpty ||
          _plan.exercises.isNotEmpty ||
          _plan.coverImage != null,
  };

  /// The name as it is stored and shown in notes.
  String get name => _nameOf(_plan);

  String? get folderName {
    for (final folder in store.folders) {
      if (folder.id == _plan.folderId) return folder.name;
    }
    return null;
  }

  PlannedExercise? exercise(String plannedId) {
    for (final planned in _plan.exercises) {
      if (planned.id == plannedId) return planned;
    }
    return null;
  }

  /// The folder can have changed with the stored workout.
  WorkoutPlan _inPlace(WorkoutPlan kept) => switch (_saved) {
    final saved? => _with(of: kept, folder: () => saved.folderId),
    null => kept,
  };

  void _reload() {
    if (_disposed) return;
    final found = _dropped ? null : storedPlan(store, _plan.id);
    if (found != null) {
      final followed = !changed;
      _saved = found;
      _plan = followed ? found : _inPlace(_plan);
    }
    // Folders can change too.
    notifyListeners();
  }

  void _onName() {
    final text = nameField.text;
    if (text != _plan.name && !(text == '' && _plan.name == unnamed)) {
      unawaited(_commit(_with(name: text)));
    }
  }

  WorkoutPlan _with({
    WorkoutPlan? of,
    String? name,
    CoverStyle? style,
    CoverColor? color,
    List<PlannedExercise>? exercises,
    String? Function()? folder,
    String? Function()? image,
  }) {
    final plan = of ?? _plan;
    return WorkoutPlan(
      id: plan.id,
      name: name ?? plan.name,
      style: style ?? plan.style,
      color: color ?? plan.color,
      coverImage: image == null ? plan.coverImage : image(),
      exercises: exercises == null
          ? plan.exercises
          : List.unmodifiable(exercises),
      folderId: folder == null ? plan.folderId : folder(),
      lastDone: plan.lastDone,
    );
  }

  Future<void> _commit(WorkoutPlan next) {
    _plan = next;
    if (!_disposed) notifyListeners();
    return flush();
  }

  /// Keeps what is not saved. Writes follow each other, and each one writes
  /// what the page shows by then.
  Future<void> flush() => _writes = _writes.then((_) => _keep());

  Future<void> _keep() async {
    if (_dropped) return;
    if (!changed) return _dropKept(_plan.id);
    try {
      await store.keepUnsaved(_plan);
    } catch (_) {
      // The changes stay on the page, and the next one writes them again.
    }
  }

  /// Removes the unsaved changes of the workout [id], never those of another.
  Future<void> _dropKept(String id) async {
    if (store.unsaved?.id != id) return;
    try {
      await store.dropUnsaved();
    } catch (_) {
      onWriteFailed?.call();
    }
  }

  /// Stores what is on the page. False when that failed, then the page keeps
  /// its changes.
  Future<bool> save() async {
    if (!changed) return true;
    final saving = planToSave(store, _plan);
    try {
      await store.savePlan(saving);
    } catch (_) {
      onWriteFailed?.call();
      return false;
    }
    _saved = saving;
    if (!_disposed) notifyListeners();
    await flush();
    return true;
  }

  /// Leaves what is stored as it is.
  Future<void> discard() async {
    _dropped = true;
    await _writes;
    await _dropKept(_plan.id);
  }

  /// A drawn cover, also in place of an own picture.
  void setStyle(CoverStyle style) =>
      unawaited(_commit(_with(style: style, image: () => null)));

  void removePicture() => unawaited(_commit(_with(image: () => null)));

  /// Lets an own picture be picked for the cover. Nothing changes without one,
  /// and false says that it could not be taken.
  Future<bool> choosePicture() async {
    try {
      final path = await pickImage?.call();
      if (path == null) return true;
      final name = await store.keepCoverPicture(path);
      await _commit(_with(image: () => name));
      return true;
    } catch (_) {
      return false;
    }
  }

  void setColor(CoverColor color) => unawaited(_commit(_with(color: color)));

  /// Moves a stored workout at once, the other changes stay unsaved.
  Future<void> setFolder(String? id) async {
    if (_saved case final saved?) {
      try {
        await store.savePlan(_with(of: saved, folder: () => id));
      } catch (_) {
        onWriteFailed?.call();
        return;
      }
    }
    await _commit(_with(folder: () => id));
  }

  /// Creates a folder and moves the workout into it. False when that failed.
  Future<bool> createFolder(String name) async {
    try {
      final folder = await store.createFolder(name.trim());
      await setFolder(folder.id);
      return true;
    } catch (_) {
      return false;
    }
  }

  void addExercises(List<String> ids) {
    final added = [
      for (final id in ids)
        if (exercises.byId(id) case final exercise?) store.plannedFor(exercise),
    ];
    if (added.isEmpty) return;
    unawaited(_commit(_with(exercises: [..._plan.exercises, ...added])));
  }

  void _replace(String plannedId, PlannedExercise by) => unawaited(
    _commit(
      _with(
        exercises: [
          for (final e in _plan.exercises) e.id == plannedId ? by : e,
        ],
      ),
    ),
  );

  void setSets(String plannedId, List<SetEntry> sets) {
    final planned = exercise(plannedId);
    if (planned == null) return;
    _replace(
      plannedId,
      PlannedExercise(
        id: planned.id,
        exercise: planned.exercise,
        sets: List.unmodifiable(sets),
        restSeconds: planned.restSeconds,
      ),
    );
  }

  void setRest(String plannedId, int seconds) {
    final planned = exercise(plannedId);
    if (planned == null) return;
    _replace(
      plannedId,
      PlannedExercise(
        id: planned.id,
        exercise: planned.exercise,
        sets: planned.sets,
        restSeconds: seconds,
      ),
    );
  }

  /// Puts another exercise in the place of one. Sets and rest stay between two
  /// strength exercises. A bodyweight one starts without the weight, and a
  /// change between strength and cardio takes the usual sets of the new one.
  /// Returns what was there before.
  RemovedExercise? swap(String plannedId, String exerciseId) {
    final index = _plan.exercises.indexWhere((e) => e.id == plannedId);
    final next = exercises.byId(exerciseId);
    if (index < 0 || next == null) return null;
    final old = _plan.exercises[index];
    final fresh = store.plannedFor(next);
    final keep =
        next.kind == ExerciseKind.strength &&
        old.exercise.kind == ExerciseKind.strength;
    _replace(
      plannedId,
      PlannedExercise(
        id: fresh.id,
        exercise: next,
        restSeconds: old.restSeconds,
        sets: !keep
            ? fresh.sets
            : next.equipment == Equipment.bodyweight
            ? [
                for (final set in old.sets)
                  SetEntry.strength(reps: set.reps, kg: 0),
              ]
            : old.sets,
      ),
    );
    return (exercise: old, index: index);
  }

  RemovedExercise? remove(String plannedId) {
    final index = _plan.exercises.indexWhere((e) => e.id == plannedId);
    if (index < 0) return null;
    final removed = _plan.exercises[index];
    unawaited(_commit(_with(exercises: [..._plan.exercises]..removeAt(index))));
    return (exercise: removed, index: index);
  }

  /// Takes back a removal, or with [replacing] a swap. Once the page is closed
  /// it changes what was saved there, and nothing after the changes were
  /// discarded or for a workout that is not stored.
  Future<void> restore(
    RemovedExercise removed, {
    bool replacing = false,
  }) async {
    if (_dropped) return;
    final closed = _disposed && !changed;
    if (closed) {
      _saved = storedPlan(store, _plan.id);
      if (_saved == null) return;
      _plan = _saved!;
    }
    final list = [..._plan.exercises];
    final index = removed.index.clamp(0, list.length);
    if (replacing && index < list.length) list.removeAt(index);
    list.insert(index, removed.exercise);
    await _commit(_with(exercises: list));
    if (closed) await save();
  }

  /// Puts the exercise at [from] so that it ends up at [to].
  void move(int from, int to) {
    final list = [..._plan.exercises];
    if (from < 0 || from >= list.length || to < 0 || to >= list.length) return;
    if (from == to) return;
    list.insert(to, list.removeAt(from));
    unawaited(_commit(_with(exercises: list)));
  }

  /// A copy of what is on the page, with exercises of its own.
  WorkoutPlan _copy() => WorkoutPlan(
    id: store.draftPlan().id,
    name: '$name copy',
    style: _plan.style,
    color: _plan.color,
    coverImage: _plan.coverImage,
    folderId: _plan.folderId,
    exercises: List.unmodifiable([
      for (final planned in _plan.exercises)
        PlannedExercise(
          id: store.plannedFor(planned.exercise).id,
          exercise: planned.exercise,
          sets: planned.sets,
          restSeconds: planned.restSeconds,
        ),
    ]),
  );

  /// Shows a copy of the workout, with the changes of the page, and returns
  /// how to take that back, or null when it failed.
  Future<Undo?> duplicate() async {
    final original = _saved;
    if (original == null) return null;
    final before = _plan;
    final unsaved = changed;
    await _writes;
    final WorkoutPlan copy;
    try {
      if (unsaved) {
        copy = _copy();
        await store.savePlan(copy);
      } else {
        copy = await store.duplicatePlan(original.id);
      }
    } catch (_) {
      return null;
    }
    await _dropKept(original.id);
    _show(copy, saved: copy);
    return () async {
      await store.deletePlan(copy.id);
      if (unsaved) await store.keepUnsaved(before);
      _show(before, saved: storedPlan(store, original.id) ?? original);
    };
  }

  void _show(WorkoutPlan plan, {required WorkoutPlan saved}) {
    if (_disposed) return;
    _saved = saved;
    _plan = plan;
    nameField.text = plan.name;
    notifyListeners();
  }

  /// Deletes the workout with its unsaved changes. The result takes it back,
  /// and is null for one that was never stored. Throws what the store throws.
  Future<Undo?> delete() async {
    await _writes;
    final changes = changed ? _plan : null;
    final undo = stored ? await store.deletePlan(_plan.id) : null;
    await discard();
    if (undo == null) return null;
    return () async {
      await undo();
      if (changes != null) await store.keepUnsaved(changes);
    };
  }

  @override
  void dispose() {
    _disposed = true;
    store.removeListener(_reload);
    // Another try for a write that failed.
    if (changed) unawaited(flush());
    nameField.dispose();
    super.dispose();
  }
}
