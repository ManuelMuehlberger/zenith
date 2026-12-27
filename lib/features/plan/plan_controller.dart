import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/pick_picture.dart';
import '../../domain/cover.dart';
import '../../domain/exercise.dart';
import '../../domain/later_writer.dart';
import '../../domain/plan.dart';
import '../../domain/plan_saving.dart';
import '../../domain/stores.dart';
import '../../domain/usual_sets.dart';

/// The name of [style] as the screen says it.
String styleName(CoverStyle style) =>
    '${style.name[0].toUpperCase()}${style.name.substring(1)}';

/// An exercise that was taken out, and where it stood.
typedef RemovedExercise = ({PlannedExercise exercise, int index});

/// What the note says after the page is left, and how to take it back.
typedef LeftPage = ({String text, Undo undo});

/// The workout on the page. Every change is stored at once, small ones that
/// follow each other after a short pause. A new workout is stored with its
/// first name, exercise or cover.
class PlanController extends ChangeNotifier {
  PlanController({
    required this.store,
    required this.exercises,
    String? planId,
    String? folderId,
    this.onWriteFailed,
    this.pickImage,
  }) {
    final found = planId == null ? null : storedPlan(store, planId);
    _plan = found ?? store.draftPlan(folderId: folderId);
    _blank = _plan;
    _openedAs(found);
    nameField.text = _typed = _plan.name;
    nameField.addListener(_onName);
    nameFocus.addListener(_onFocus);
    store.addListener(_reload);
  }

  final PlanStore store;
  final ExerciseStore exercises;
  VoidCallback? onWriteFailed;

  /// Picks an own picture for the cover.
  final PickImage? pickImage;
  final nameField = TextEditingController();
  final nameFocus = FocusNode();

  late WorkoutPlan _plan;

  /// A new workout before anything was chosen.
  late final WorkoutPlan _blank;

  /// The workout as it was when the page was opened, and how to get it back.
  /// Null for a new one.
  WorkoutPlan? _before;
  Undo? _back;

  /// Whether something was written since then.
  var _wrote = false;

  /// What the name field holds.
  var _typed = '';

  /// The workout was deleted: nothing is stored any more.
  var _dropped = false;
  var _disposed = false;
  late final LaterWriter<WorkoutPlan> _writer = LaterWriter(
    _store,
    onFailed: () => onWriteFailed?.call(),
  );

  WorkoutPlan get plan => _plan;

  /// Whether the workout was made on this page.
  bool get isNew => _before == null;

  /// Whether the workout is stored, or about to be.
  bool get stored => _holds(_plan);

  /// The name as it is stored and shown in notes.
  String get name => nameToSave(_plan);

  /// What a workout started from here takes along.
  WorkoutPlan get toStart => planToSave(store, _plan);

  void _openedAs(WorkoutPlan? plan) {
    _before = plan;
    _back = plan == null ? null : store.restorerOf(plan.id);
    _wrote = false;
  }

  bool _holds(WorkoutPlan plan) =>
      _before != null ||
      _typed.trim().isNotEmpty ||
      plan.exercises.isNotEmpty ||
      plan.coverImage != null ||
      plan.style != _blank.style ||
      plan.color != _blank.color;

  /// A new workout that was emptied again does not stay.
  Future<void> _store(WorkoutPlan plan) async {
    if (_holds(plan)) {
      _wrote = true;
      await store.savePlan(planToSave(store, plan));
    } else if (storedPlan(store, plan.id) != null) {
      await store.deletePlan(plan.id);
    }
  }

  /// Writes what is not stored yet. False when that failed.
  Future<bool> flush() => _writer.flush();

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

  /// Follows what is stored, unless the page is ahead of it.
  void _reload() {
    if (_disposed) return;
    final found = _dropped ? null : storedPlan(store, _plan.id);
    if (found != null && !_writer.busy) {
      _plan = found;
      if (nameToSave(found) != (_typed.trim().isEmpty ? unnamed : _typed)) {
        nameField.text = _typed = found.name;
      }
    }
    // Folders can change too.
    notifyListeners();
  }

  void _onName() {
    final text = _typed = nameField.text;
    if (text != _plan.name && !(text == '' && _plan.name == unnamed)) {
      _change(_with(name: text), gather: true);
    }
  }

  void _onFocus() {
    if (!nameFocus.hasFocus) unawaited(flush());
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

  /// Shows [next] and stores it, with [gather] after a short pause.
  void _change(WorkoutPlan next, {bool gather = false}) {
    if (_dropped) return;
    _plan = next;
    if (!_disposed) notifyListeners();
    _writer.put(next, gather: gather);
  }

  /// Called when the page is left. Null when the workout is as it was.
  LeftPage? leave() {
    if (_dropped) return null;
    final written = _writer.finish();
    final before = _before;
    if (before == null) {
      if (!_holds(_plan)) return null;
      final id = _plan.id;
      return (
        text: '$name added',
        undo: _takingBack(written, () async {
          if (storedPlan(store, id) != null) await store.deletePlan(id);
        }),
      );
    }
    final back = _back!;
    if (samePlan(_plan, before) && _plan.folderId == before.folderId) {
      // Steps there and back can have rewritten what says more than the page.
      unawaited(
        written
            .then((_) => _wrote ? back() : null)
            .catchError((Object _) => onWriteFailed?.call()),
      );
      return null;
    }
    return (text: '$name changed', undo: _takingBack(written, back));
  }

  Undo _takingBack(Future<bool> written, Undo back) => () async {
    _writer.drop();
    await written;
    await back();
  };

  /// A drawn cover, also in place of an own picture.
  void setStyle(CoverStyle style) =>
      _change(_with(style: style, image: () => null));

  void removePicture() => _change(_with(image: () => null));

  /// Lets an own picture be picked for the cover. Nothing changes without one,
  /// and false says that it could not be taken.
  Future<bool> choosePicture() async {
    try {
      final path = await pickImage?.call();
      if (path == null) return true;
      final name = await store.keepCoverPicture(path);
      _change(_with(image: () => name));
      return true;
    } catch (_) {
      return false;
    }
  }

  void setColor(CoverColor color) => _change(_with(color: color));

  Future<void> setFolder(String? id) async {
    _change(_with(folder: () => id));
    await flush();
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
    _change(_with(exercises: [..._plan.exercises, ...added]));
  }

  void _replace(String plannedId, PlannedExercise by, {bool gather = false}) =>
      _change(
        _with(
          exercises: [
            for (final e in _plan.exercises) e.id == plannedId ? by : e,
          ],
        ),
        gather: gather,
      );

  void setSets(String plannedId, List<SetEntry> sets) {
    final planned = exercise(plannedId);
    if (planned == null) return;
    _replace(
      plannedId,
      planned.copyWith(sets: List.unmodifiable(sets)),
      gather: true,
    );
  }

  /// How the weight goes on, with the sets that go with that.
  void setWay(
    String plannedId,
    WeightWay way, {
    int? topReps,
    List<SetEntry>? sets,
  }) {
    final planned = exercise(plannedId);
    if (planned == null) return;
    _replace(
      plannedId,
      planned.copyWith(
        way: way,
        topReps: topReps,
        sets: sets == null ? null : List.unmodifiable(sets),
      ),
      gather: true,
    );
  }

  void setRest(String plannedId, int seconds) {
    final planned = exercise(plannedId);
    if (planned == null) return;
    _replace(plannedId, planned.copyWith(restSeconds: seconds), gather: true);
  }

  /// Puts another exercise in the place of one. Sets, rest and the way of the
  /// weight stay between two strength exercises, the weight is that of the new
  /// one. A change between strength and cardio takes the usual sets of the new
  /// one.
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
    final kg = next.equipment == Equipment.bodyweight
        ? 0.0
        : measuredSets(fresh.sets).firstOrNull?.kg ?? 0;
    _replace(
      plannedId,
      PlannedExercise(
        id: fresh.id,
        exercise: next,
        restSeconds: old.restSeconds,
        way: keep ? old.way : WeightWay.last,
        topReps: keep ? old.topReps : null,
        // Not the usual sets: a swap is not an added exercise.
        sets: !keep
            ? plainSets(next, kg: kg, level: next.logsLevel ? 5 : 0)
            : [
                for (final set in old.sets)
                  // A warm-up or wind-down starts with its own of last time.
                  set.copyWith(kg: set.kind.isMeasured ? kg : 0),
              ],
      ),
    );
    return (exercise: old, index: index);
  }

  RemovedExercise? remove(String plannedId) {
    final index = _plan.exercises.indexWhere((e) => e.id == plannedId);
    if (index < 0) return null;
    final removed = _plan.exercises[index];
    _change(_with(exercises: [..._plan.exercises]..removeAt(index)));
    return (exercise: removed, index: index);
  }

  /// Takes back a removal, or with [replacing] a swap. Once the page is closed
  /// it changes what was saved there, and nothing after the workout was
  /// deleted or for one that is not stored.
  Future<void> restore(
    RemovedExercise removed, {
    bool replacing = false,
  }) async {
    if (_dropped) return;
    if (_disposed && !_writer.busy) {
      final found = storedPlan(store, _plan.id);
      if (found == null) return;
      _plan = found;
    }
    final list = [..._plan.exercises];
    final index = removed.index.clamp(0, list.length);
    if (replacing && index < list.length) list.removeAt(index);
    list.insert(index, removed.exercise);
    _change(_with(exercises: list));
    await flush();
  }

  /// Puts the exercise at [from] so that it ends up at [to].
  void move(int from, int to) {
    final list = [..._plan.exercises];
    if (from < 0 || from >= list.length || to < 0 || to >= list.length) return;
    if (from == to) return;
    list.insert(to, list.removeAt(from));
    _change(_with(exercises: list), gather: true);
  }

  /// Shows a copy of the workout and returns how to take that back, or null
  /// when it failed.
  Future<Undo?> duplicate() async {
    if (!stored || !await flush()) return null;
    final id = _plan.id;
    final before = _before;
    final back = _back;
    final wrote = _wrote;
    final WorkoutPlan copy;
    try {
      copy = await store.duplicatePlan(id);
    } catch (_) {
      return null;
    }
    _show(copy);
    _openedAs(copy);
    return () async {
      await flush();
      await store.deletePlan(copy.id);
      final original = storedPlan(store, id);
      if (original == null) return;
      _show(original);
      _before = before;
      _back = back;
      _wrote = wrote;
    };
  }

  void _show(WorkoutPlan plan) {
    _plan = plan;
    _typed = plan.name;
    if (_disposed) return;
    nameField.text = plan.name;
    notifyListeners();
  }

  /// Deletes the workout. The result takes it back, and is null for one that
  /// was never stored. Throws what the store throws.
  Future<Undo?> delete() async {
    final unwritten = await flush() ? null : _plan;
    _dropped = true;
    final Undo? undo;
    try {
      undo = storedPlan(store, _plan.id) == null
          ? null
          : await store.deletePlan(_plan.id);
    } catch (_) {
      _dropped = false;
      rethrow;
    }
    _writer.drop();
    if (undo == null) return null;
    final restore = undo;
    return () async {
      await restore();
      if (unwritten != null) {
        await store.savePlan(planToSave(store, unwritten));
      }
    };
  }

  @override
  void dispose() {
    _disposed = true;
    store.removeListener(_reload);
    // Another try for a write that failed.
    unawaited(flush());
    nameField.dispose();
    nameFocus.dispose();
    super.dispose();
  }
}
