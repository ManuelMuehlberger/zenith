import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';
import 'package:uuid/uuid.dart';

import '../domain/cover.dart';
import '../domain/exercise.dart';
import '../domain/history.dart';
import '../domain/plan.dart';
import '../domain/plan_saving.dart';
import '../domain/stores.dart';
import '../domain/usual_sets.dart';
import '../models/workout_folder.dart';
import '../services/dao/plan_dao.dart';
import '../services/dao/plan_draft_dao.dart';
import '../services/workout_template_service.dart';
import 'exercise_pictures.dart';
import 'exercise_store.dart';
import 'plan_mapping.dart';
import 'serial_queue.dart';
import 'starter_plans.dart';

/// Sets, reps and cardio values of an exercise that joins a plan.

// The order in which new workouts get their covers (CV4).
const _styles = [
  CoverStyle.mosaic,
  CoverStyle.horizon,
  CoverStyle.rings,
  CoverStyle.bloom,
  CoverStyle.thread,
  CoverStyle.braid,
];

/// Plans and folders on top of [WorkoutTemplateService]. When a plan was last
/// done follows from the history, so it is right after every change of it.
// policy: allow-public-api the PlanStore of the real app.
class StoredPlanStore extends ChangeNotifier implements PlanStore {
  StoredPlanStore({
    required this.exercises,
    required this.history,
    required this.profile,
    WorkoutTemplateService? service,
    DateTime Function()? now,
  }) : _service = service ?? WorkoutTemplateService.instance,
       _now = now ?? DateTime.now {
    history.addListener(notifyListeners);
  }

  final StoredExerciseStore exercises;
  final HistoryStore history;
  final ProfileStore profile;
  final WorkoutTemplateService _service;
  final DateTime Function() _now;
  final Logger _logger = Logger('StoredPlanStore');
  final SerialQueue _queue = SerialQueue();
  final PlanDraftDao _drafts = PlanDraftDao();
  final ExercisePictures _pictures = ExercisePictures();

  List<StoredPlan> _stored = const [];
  List<PlanFolder> _folders = const [];
  List<WorkoutPlan> _plans = const [];
  (List<StoredPlan>, List<PastWorkout>, Object, int)? _mapped;

  Future<void> load() => _queue.run(_read);

  Future<void> _read() async {
    await _pictures.open();
    await _service.reloadFolders();
    final stored = await _service.readPlans();
    _folders = List.unmodifiable([
      for (final WorkoutFolder folder in _service.folders)
        PlanFolder(id: folder.id, name: folder.name),
    ]);
    _stored = _inListOrder(stored);
    notifyListeners();
  }

  @override
  String? get coverFolder => _pictures.directory;

  @override
  Future<String> keepCoverPicture(String path) =>
      _pictures.keep(path, prefix: ExercisePictures.coverPrefix);

  @override
  Undo? restorerOf(String id) {
    final kept = _storedOf(id);
    return kept == null
        ? null
        : () => _change(() => _service.savePlans([kept], keepPlaces: true));
  }

  @override
  Future<TakenOver?> storeUnsaved() async {
    final content = await _drafts.read();
    if (content == null) return null;
    final WorkoutPlan kept;
    try {
      kept = draftPlanOf(content, infoOf: exercises.infoOf);
    } catch (error, stackTrace) {
      // What cannot be read is left stored.
      _logger.warning('Failed to read the unsaved changes', error, stackTrace);
      return null;
    }
    final stored = storedPlan(this, kept.id);
    // Saved already, or a new workout with nothing in it.
    final nothing = stored != null
        ? samePlan(kept, stored)
        : kept.name.trim().isEmpty &&
              kept.exercises.isEmpty &&
              kept.coverImage == null;
    final back = restorerOf(kept.id);
    if (!nothing) {
      // Since then the workout can have moved to another folder.
      final folder = stored == null ? kept.folderId : stored.folderId;
      await savePlan(planToSave(this, _inFolder(kept, folder)));
    }
    try {
      await _drafts.clear();
    } catch (error, stackTrace) {
      // At the next start they say nothing new and are dropped.
      _logger.severe('Failed to drop the unsaved', error, stackTrace);
    }
    if (nothing) return null;
    return (
      name: nameToSave(kept),
      isNew: back == null,
      undo: back ?? () => deletePlan(kept.id),
    );
  }

  WorkoutPlan _inFolder(WorkoutPlan plan, String? folderId) => WorkoutPlan(
    id: plan.id,
    name: plan.name,
    style: plan.style,
    color: plan.color,
    coverImage: plan.coverImage,
    exercises: plan.exercises,
    folderId: folderId,
  );

  /// Those without a folder first, then folder by folder.
  List<StoredPlan> _inListOrder(List<StoredPlan> stored) {
    final known = {for (final folder in _folders) folder.id};
    return [
      for (final plan in stored)
        if (!known.contains(plan.template.folderId)) plan,
      for (final folder in _folders)
        for (final plan in stored)
          if (plan.template.folderId == folder.id) plan,
    ];
  }

  int get _restSeconds => profile.profile?.restSeconds ?? 120;

  @override
  List<WorkoutPlan> get plans {
    final workouts = history.workouts;
    final source = (_stored, workouts, exercises.version, _restSeconds);
    if (source == _mapped) return _plans;
    _mapped = source;
    final lastDone = <String, DateTime>{};
    // Newest first.
    for (final workout in workouts) {
      if (workout.planId case final id?) {
        lastDone.putIfAbsent(id, () => workout.startedAt);
      }
    }
    return _plans = List.unmodifiable([
      for (final stored in _stored)
        planOf(
          stored,
          infoOf: exercises.infoOf,
          defaultRestSeconds: _restSeconds,
          lastDone: lastDone[stored.template.id],
        ),
    ]);
  }

  @override
  List<PlanFolder> get folders => _folders;

  @override
  WorkoutPlan draftPlan({String? folderId}) => _draft(_stored.length, folderId);

  WorkoutPlan _draft(int number, [String? folderId]) => WorkoutPlan(
    id: const Uuid().v4(),
    name: '',
    style: _styles[number % _styles.length],
    color: CoverColor.values[number % CoverColor.values.length],
    folderId: folderId,
  );

  @override
  PlannedExercise plannedFor(ExerciseInfo exercise) {
    final usual = usualFor(exercise, newLevel: exercise.logsLevel ? 5 : 0);
    return PlannedExercise(
      id: const Uuid().v4(),
      exercise: exercise,
      restSeconds: usual.restSeconds,
      sets: usual.sets,
    );
  }

  /// How the person does [exercise], see [usualSets].
  UsualSets usualFor(ExerciseInfo exercise, {int newLevel = 0}) => usualSets(
    exercise,
    history: history.workouts,
    today: _now(),
    usualRest: _restSeconds,
    plans: plans,
    kg: _lastBestKg(exercise.id),
    newLevel: newLevel,
  );

  /// The heaviest set of the last workout with this exercise.
  double _lastBestKg(String exerciseId) {
    for (final workout in history.workouts) {
      final sets = [
        for (final done in workout.exercises)
          if (done.exercise.id == exerciseId) ...measuredSets(done.sets),
      ];
      if (sets.isEmpty) continue;
      return sets.fold(0, (best, set) => set.kg > best ? set.kg : best);
    }
    return 0;
  }

  StoredPlan? _storedOf(String id) =>
      _stored.where((plan) => plan.template.id == id).firstOrNull;

  StoredPlan _toStore(WorkoutPlan plan) => storedPlanOf(
    plan,
    stored: _storedOf(plan.id),
    defaultRestSeconds: _restSeconds,
  );

  /// Writes and then reads what is stored. Only a failed write is an error.
  Future<T> _change<T>(Future<T> Function() write) => _queue.run(() async {
    final result = await write();
    try {
      await _read();
    } catch (error, stackTrace) {
      _logger.severe('Failed to read the plans', error, stackTrace);
    }
    return result;
  });

  @override
  Future<void> savePlan(WorkoutPlan plan) =>
      _change(() => _service.savePlans([_toStore(plan)]));

  @override
  Future<WorkoutPlan> duplicatePlan(String id) async {
    final copyId = await _change(() {
      final original = _storedOf(id);
      if (original == null) throw StateError('Plan not found: $id');
      return _service.duplicatePlan(id, name: '${original.template.name} copy');
    });
    return plans.firstWhere((plan) => plan.id == copyId);
  }

  @override
  Future<Undo> deletePlan(String id) async =>
      _undoable(await _change(() => _service.deletePlanWithUndo(id)));

  Undo _undoable(Future<void> Function() restore) =>
      () => _change(restore);

  @override
  Future<void> addStarter(StarterPlan starter) => _change(() {
    final workouts = starterPlans[starter]!;
    return _service.savePlans([
      for (final (index, workout) in workouts.indexed)
        _toStore(_starterPlan(workout, _stored.length + index)),
    ]);
  });

  WorkoutPlan _starterPlan(StarterWorkout workout, int number) {
    final draft = _draft(number);
    return WorkoutPlan(
      id: draft.id,
      name: workout.name,
      style: draft.style,
      color: draft.color,
      exercises: [
        for (final (:slug, :sets, :reps) in workout.exercises)
          PlannedExercise(
            id: const Uuid().v4(),
            exercise:
                exercises.byId(slug) ??
                (throw StateError('Exercise not found: $slug')),
            restSeconds: _restSeconds,
            sets: List.filled(sets, SetEntry.strength(reps: reps, kg: 0)),
          ),
      ],
    );
  }

  @override
  Future<PlanFolder> createFolder(String name) => _change(() async {
    final folder = await _service.createFolder(name.trim());
    return PlanFolder(id: folder.id, name: folder.name);
  });

  @override
  Future<void> renameFolder(String id, String name) => _change(() {
    final folder = _service.getFolderById(id);
    if (folder == null) throw StateError('Folder not found: $id');
    return _service.updateFolder(folder.copyWith(name: name.trim()));
  });

  @override
  Future<Undo> removeFolder(String id) async =>
      _undoable(await _change(() => _service.removeFolderWithUndo(id)));

  @override
  Future<Undo> movePlan(String id, {String? folderId, String? before}) async =>
      _undoable(
        await _change(
          () =>
              _service.movePlanWithUndo(id, folderId: folderId, before: before),
        ),
      );

  @override
  Future<Undo> moveFolder(String id, {String? before}) async => _undoable(
    await _change(() => _service.moveFolderWithUndo(id, before: before)),
  );

  @override
  void dispose() {
    history.removeListener(notifyListeners);
    super.dispose();
  }
}
