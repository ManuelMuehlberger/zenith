import 'dart:async';

import 'package:material_ui/material_ui.dart';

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

/// The workout on the page. Every change is kept here first and then written,
/// so a failed write loses nothing and the next one carries it along.
///
/// A new workout is only stored once it has a name or an exercise.
class PlanController extends ChangeNotifier {
  PlanController({
    required this.store,
    required this.exercises,
    String? planId,
    String? folderId,
    this.onWriteFailed,
  }) {
    final found = planId == null ? null : _find(planId);
    _plan = found ?? store.draftPlan(folderId: folderId);
    _stored = found != null;
    _new = found == null;
    nameField.text = _plan.name;
    nameField.addListener(_onName);
    store.addListener(_reload);
  }

  final PlanStore store;
  final ExerciseStore exercises;
  VoidCallback? onWriteFailed;
  final nameField = TextEditingController();

  late WorkoutPlan _plan;

  /// Whether the store knows the workout.
  late bool _stored;

  /// Whether this page made the workout.
  late bool _new;

  /// Whether there are changes the store does not have.
  var _dirty = false;
  var _disposed = false;
  Future<bool> _writes = Future.value(true);

  WorkoutPlan get plan => _plan;
  bool get stored => _stored;

  /// The name as it is stored and shown in notes.
  String get name => _plan.name.trim().isEmpty ? unnamed : _plan.name.trim();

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

  WorkoutPlan? _find(String id) {
    for (final plan in store.plans) {
      if (plan.id == id) return plan;
    }
    return null;
  }

  void _reload() {
    if (_disposed) return;
    final found = _dirty || !_stored ? null : _find(_plan.id);
    if (found != null) _plan = found;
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
    String? name,
    CoverStyle? style,
    CoverColor? color,
    List<PlannedExercise>? exercises,
    String? Function()? folder,
  }) => WorkoutPlan(
    id: _plan.id,
    name: name ?? _plan.name,
    style: style ?? _plan.style,
    color: color ?? _plan.color,
    exercises: exercises == null
        ? _plan.exercises
        : List.unmodifiable(exercises),
    folderId: folder == null ? _plan.folderId : folder(),
    lastDone: _plan.lastDone,
  );

  Future<bool> _commit(WorkoutPlan next) {
    _plan = next;
    _dirty = true;
    if (!_disposed) notifyListeners();
    return flush();
  }

  /// Writes what is not stored yet. False when that failed.
  Future<bool> flush() => _writes = _writes.then((_) => _write());

  Future<bool> _write() async {
    final saving = _plan;
    final empty = saving.name.trim().isEmpty && saving.exercises.isEmpty;
    if (!_dirty || (!_stored && empty)) return true;
    try {
      await store.savePlan(
        WorkoutPlan(
          id: saving.id,
          name: saving.name.trim().isEmpty ? unnamed : saving.name.trim(),
          style: saving.style,
          color: saving.color,
          exercises: saving.exercises,
          folderId: saving.folderId,
          lastDone: saving.lastDone,
        ),
      );
    } catch (_) {
      onWriteFailed?.call();
      return false;
    }
    _stored = true;
    if (identical(saving, _plan)) _dirty = false;
    return true;
  }

  void setStyle(CoverStyle style) => unawaited(_commit(_with(style: style)));

  void setColor(CoverColor color) => unawaited(_commit(_with(color: color)));

  void setFolder(String? id) => unawaited(_commit(_with(folder: () => id)));

  /// Creates a folder and moves the workout into it. False when that failed.
  Future<bool> createFolder(String name) async {
    try {
      final folder = await store.createFolder(name.trim());
      setFolder(folder.id);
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

  /// Takes back a removal, or with [replacing] a swap. Works after the page
  /// is closed, so it starts from what is stored now.
  Future<bool> restore(RemovedExercise removed, {bool replacing = false}) {
    if (_disposed && !_dirty) _plan = _find(_plan.id) ?? _plan;
    final list = [..._plan.exercises];
    final index = removed.index.clamp(0, list.length);
    if (replacing && index < list.length) list.removeAt(index);
    list.insert(index, removed.exercise);
    return _commit(_with(exercises: list));
  }

  /// Puts the exercise at [from] so that it ends up at [to].
  void move(int from, int to) {
    final list = [..._plan.exercises];
    if (from < 0 || from >= list.length || to < 0 || to >= list.length) return;
    if (from == to) return;
    list.insert(to, list.removeAt(from));
    unawaited(_commit(_with(exercises: list)));
  }

  /// Shows a copy of the workout and returns how to take that back, or null
  /// when it failed.
  Future<Undo?> duplicate() async {
    if (!await flush() || !_stored) return null;
    final original = _plan;
    final WorkoutPlan copy;
    try {
      copy = await store.duplicatePlan(original.id);
    } catch (_) {
      return null;
    }
    _show(copy);
    return () async {
      await store.deletePlan(copy.id);
      _show(_find(original.id) ?? original);
    };
  }

  void _show(WorkoutPlan plan) {
    if (_disposed) return;
    _plan = plan;
    _stored = true;
    _new = false;
    _dirty = false;
    nameField.text = plan.name;
    notifyListeners();
  }

  /// Deletes the workout. The result takes it back, and is null for one that
  /// was never stored. Throws what the store throws.
  Future<Undo?> delete() async {
    await flush();
    final undo = _stored ? await store.deletePlan(_plan.id) : null;
    // Nothing is left to write.
    _dirty = false;
    _stored = false;
    _new = false;
    return undo;
  }

  /// A new workout that was emptied again is not kept.
  Future<void> _close(String typed) async {
    await flush();
    if (_new && _stored && _plan.exercises.isEmpty && typed.trim().isEmpty) {
      try {
        await store.deletePlan(_plan.id);
      } catch (_) {
        onWriteFailed?.call();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    store.removeListener(_reload);
    unawaited(_close(nameField.text));
    nameField.dispose();
    super.dispose();
  }
}
