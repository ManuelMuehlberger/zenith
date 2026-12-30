import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../data/exercise_search.dart';
import '../domain/backup_contents.dart';
import '../domain/cover.dart';
import '../domain/exercise.dart';
import '../domain/history.dart';
import '../domain/muscle.dart';
import '../domain/plan.dart';
import '../domain/plan_saving.dart';
import '../domain/profile.dart';
import '../domain/session.dart';
import '../domain/similarity.dart';
import '../domain/stores.dart';
import '../domain/usual_sets.dart';
import 'sample_data.dart';

/// Listeners of any sample store hear of every change.
// policy: allow-public-api base of the sample stores in several files.
abstract class SampleStore implements Listenable {
  SampleStore(this.data);
  final SampleData data;

  @override
  void addListener(VoidCallback listener) => data.addListener(listener);

  @override
  void removeListener(VoidCallback listener) => data.removeListener(listener);
}

// policy: allow-public-api one of the sample stores.
class SampleProfileStore extends SampleStore implements ProfileStore {
  SampleProfileStore(super.data);

  @override
  Profile? get profile => data.profile;

  @override
  Profile get newProfile => const Profile(name: '');

  @override
  Future<void> save(Profile profile) async {
    data.command();
    data.profile = profile;
    if (!profile.restTimer) data.rest = null;
    data.changed();
  }

  @override
  Future<void> saveBodyWeight(double kg) async {
    data.command();
    data.putBodyWeight(kg);
    data.changed();
  }

  @override
  Future<Undo> changeBodyWeight(DateTime day, double? kg) async {
    data.command();
    final before = [...data.bodyWeights];
    data.putBodyWeight(kg, on: day);
    data.changed();
    return () async {
      data.command();
      data.bodyWeights
        ..clear()
        ..addAll(before);
      data.changed();
    };
  }
}

// policy: allow-public-api one of the sample stores.
class SampleExerciseStore extends SampleStore implements ExerciseStore {
  SampleExerciseStore(super.data);

  @override
  List<ExerciseInfo> get all {
    final uses = {for (final e in data.exercises) e.id: data.uses(e.id)};
    final shown = data.exercises
        .where((e) => !data.deletedExercises.contains(e.id))
        .toList();
    shown.sort((a, b) {
      final byUse = uses[b.id]!.compareTo(uses[a.id]!);
      return byUse != 0 ? byUse : a.name.compareTo(b.name);
    });
    return List.unmodifiable(shown);
  }

  @override
  ExerciseInfo? byId(String id) {
    for (final exercise in all) {
      if (exercise.id == id) return exercise;
    }
    return null;
  }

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
    final exercise = byId(id);
    if (exercise == null) return const [];
    final uses = <String, ExerciseUse>{};
    for (final workout in data.history.reversed) {
      for (final done in {for (final e in workout.exercises) e.exercise.id}) {
        final count = (uses[done]?.count ?? 0) + 1;
        uses[done] = (count: count, last: workout.startedAt);
      }
    }
    return rankedBySimilarity(
      exercise,
      all,
      now: data.now(),
      switches: data.switches,
      uses: uses,
    );
  }

  @override
  bool isNameTaken(String name) {
    final wanted = name.trim().toLowerCase();
    return all.any((e) => e.name.toLowerCase() == wanted);
  }

  @override
  Future<ExerciseInfo> create(OwnExerciseDraft draft) async {
    data.command();
    final exercise = _fromDraft(data.nextId(slug(draft.name)), draft);
    data.exercises.add(exercise);
    data.changed();
    return exercise;
  }

  @override
  Future<void> update(String id, OwnExerciseDraft draft) async {
    data.command();
    final index = data.exercises.indexWhere((e) => e.id == id);
    data.exercises[index] = _withLoadsPlates(
      _fromDraft(id, draft),
      data.exercises[index].loadsPlates,
    );
    data.changed();
  }

  @override
  Undo restorerOf(String id) {
    final before = data.exercises.firstWhere((e) => e.id == id);
    return () async {
      data.command();
      data.exercises[data.exercises.indexWhere((e) => e.id == id)] = before;
      data.changed();
    };
  }

  @override
  Future<Undo> delete(String id) async {
    data.command();
    data.deletedExercises.add(id);
    final before = [...data.plans];
    for (final (index, plan) in before.indexed) {
      data.plans[index] = _without(plan, id);
    }
    data.changed();
    return () async {
      data.deletedExercises.remove(id);
      for (final plan in before) {
        final now = data.plans.indexWhere((p) => p.id == plan.id);
        if (now >= 0) data.plans[now] = plan;
      }
      data.changed();
    };
  }

  WorkoutPlan _without(WorkoutPlan plan, String exerciseId) => WorkoutPlan(
    id: plan.id,
    name: plan.name,
    style: plan.style,
    color: plan.color,
    coverImage: plan.coverImage,
    folderId: plan.folderId,
    lastDone: plan.lastDone,
    exercises: List.unmodifiable(
      plan.exercises.where((e) => e.exercise.id != exerciseId),
    ),
  );

  @override
  List<ExerciseInfo> get deleted => List.unmodifiable(
    data.exercises.where((e) => data.deletedExercises.contains(e.id)),
  );

  @override
  Future<void> bringBack(String id) async {
    data.command();
    data.deletedExercises.remove(id);
    data.changed();
  }

  @override
  Future<void> setLoadsPlates(String id, bool value) async {
    data.command();
    final index = data.exercises.indexWhere((e) => e.id == id);
    final changed = _withLoadsPlates(data.exercises[index], value);
    data.exercises[index] = changed;
    final running = data.running;
    if (running != null) {
      data.running = RunningWorkout(
        id: running.id,
        planId: running.planId,
        name: running.name,
        style: running.style,
        color: running.color,
        coverImage: running.coverImage,
        startedAt: running.startedAt,
        currentExerciseId: running.currentExerciseId,
        lastLoggedAt: running.lastLoggedAt,
        exercises: List.unmodifiable([
          for (final exercise in running.exercises)
            exercise.exercise.id == id
                ? SessionExercise(
                    id: exercise.id,
                    exercise: changed,
                    restSeconds: exercise.restSeconds,
                    sets: exercise.sets,
                  )
                : exercise,
        ]),
      );
    }
    data.changed();
  }

  ExerciseInfo _withLoadsPlates(ExerciseInfo old, bool value) => ExerciseInfo(
    id: old.id,
    name: old.name,
    kind: old.kind,
    equipment: old.equipment,
    main: old.main,
    helpers: old.helpers,
    parts: old.parts,
    alsoWorks: old.alsoWorks,
    steps: old.steps,
    note: old.note,
    imagePath: old.imagePath,
    isOwn: old.isOwn,
    logsLevel: old.logsLevel,
    loadsPlates: value,
  );

  ExerciseInfo _fromDraft(String id, OwnExerciseDraft draft) => ExerciseInfo(
    id: id,
    name: draft.name.trim(),
    kind: draft.kind,
    equipment: draft.equipment ?? Equipment.bodyweight,
    main: draft.main,
    helpers: List.unmodifiable(draft.helpers),
    note: draft.note,
    imagePath: draft.imagePath,
    isOwn: true,
    logsLevel: draft.logsLevel,
  );
}

// policy: allow-public-api one of the sample stores.
class SamplePlanStore extends SampleStore implements PlanStore {
  SamplePlanStore(super.data);

  /// The folder of the last picture, as samples keep none of their own.
  @override
  String? coverFolder;

  @override
  Future<String> keepCoverPicture(String path) async {
    data.command();
    final file = File(path);
    coverFolder = file.parent.path;
    return file.uri.pathSegments.last;
  }

  @override
  List<WorkoutPlan> get plans =>
      List.unmodifiable(data.plans.map(_withLastDone));

  @override
  List<PlanFolder> get folders => List.unmodifiable(data.folders);

  WorkoutPlan _withLastDone(WorkoutPlan plan) {
    for (final workout in data.history) {
      if (workout.planId == plan.id) {
        return copyPlan(plan, lastDone: workout.startedAt);
      }
    }
    return plan;
  }

  @override
  Undo? restorerOf(String id) {
    final index = data.plans.indexWhere((p) => p.id == id);
    if (index < 0) return null;
    final kept = data.plans[index];
    return () async {
      data.command();
      final now = data.plans.indexWhere((p) => p.id == id);
      if (now < 0) {
        data.plans.insert(math.min(index, data.plans.length), kept);
      } else {
        data.plans[now] = kept;
      }
      data.changed();
    };
  }

  @override
  Future<TakenOver?> storeUnsaved() async {
    final kept = data.unsaved;
    if (kept == null) return null;
    final back = restorerOf(kept.id);
    final stored = storedPlan(this, kept.id);
    if (stored != null && samePlan(kept, stored)) {
      data.unsaved = null;
      return null;
    }
    await savePlan(planToSave(this, kept));
    data.unsaved = null;
    return (
      name: nameToSave(kept),
      isNew: back == null,
      undo: back ?? () => deletePlan(kept.id),
    );
  }

  @override
  WorkoutPlan draftPlan({String? folderId}) {
    const styles = [
      CoverStyle.mosaic,
      CoverStyle.horizon,
      CoverStyle.rings,
      CoverStyle.bloom,
    ];
    final number = data.plans.length;
    return WorkoutPlan(
      id: data.nextId('plan'),
      name: '',
      style: styles[number % styles.length],
      color: CoverColor.values[number % CoverColor.values.length],
      folderId: folderId,
    );
  }

  @override
  PlannedExercise plannedFor(ExerciseInfo exercise) =>
      plannedExercise(data, exercise);

  @override
  Future<void> savePlan(WorkoutPlan plan) async {
    data.command();
    final index = data.plans.indexWhere((p) => p.id == plan.id);
    if (index < 0) {
      data.plans.add(plan);
    } else {
      data.plans[index] = plan;
    }
    data.changed();
  }

  @override
  Future<WorkoutPlan> duplicatePlan(String id) async {
    data.command();
    final index = data.plans.indexWhere((p) => p.id == id);
    final original = data.plans[index];
    final copy = copyPlan(
      original,
      id: data.nextId('plan'),
      name: '${original.name} copy',
    );
    data.plans.insert(index + 1, copy);
    data.changed();
    return copy;
  }

  @override
  Future<Undo> deletePlan(String id) async {
    data.command();
    final index = data.plans.indexWhere((p) => p.id == id);
    final plan = data.plans.removeAt(index);
    data.changed();
    return () async {
      data.plans.insert(index, plan);
      data.changed();
    };
  }

  @override
  Future<void> addStarter(StarterPlan starter) async {
    data.command();
    for (final (name, exercises) in sampleStarters[starter]!) {
      final draft = draftPlan();
      data.plans.add(
        copyPlan(
          draft,
          name: name,
          exercises: [
            for (final exercise in exercises)
              plannedFor(data.exerciseNamed(exercise)),
          ],
        ),
      );
    }
    data.changed();
  }

  @override
  Future<PlanFolder> createFolder(String name) async {
    data.command();
    final folder = PlanFolder(id: data.nextId('folder'), name: name);
    data.folders.add(folder);
    data.changed();
    return folder;
  }

  @override
  Future<void> renameFolder(String id, String name) async {
    data.command();
    final index = data.folders.indexWhere((f) => f.id == id);
    data.folders[index] = PlanFolder(id: id, name: name);
    data.changed();
  }

  @override
  Future<Undo> removeFolder(String id) async {
    data.command();
    final index = data.folders.indexWhere((f) => f.id == id);
    final folder = data.folders.removeAt(index);
    final inside = {
      for (final plan in data.plans)
        if (plan.folderId == id) plan.id,
    };
    _move(inside, null);
    return () async {
      data.folders.insert(index, folder);
      _move(inside, id);
    };
  }

  @override
  Future<Undo> movePlan(String id, {String? folderId, String? before}) async {
    data.command();
    final kept = [...data.plans];
    data.plans.add(
      data.plans.removeAt(data.plans.indexWhere((p) => p.id == id)),
    );
    _move({id}, folderId);
    final place = data.plans.indexWhere((p) => p.id == before);
    if (place >= 0) data.plans.insert(place, data.plans.removeLast());
    data.changed();
    return () async {
      data.plans
        ..clear()
        ..addAll(kept);
      data.changed();
    };
  }

  @override
  Future<Undo> moveFolder(String id, {String? before}) async {
    data.command();
    final kept = [...data.folders];
    final folder = data.folders.removeAt(
      data.folders.indexWhere((f) => f.id == id),
    );
    final place = data.folders.indexWhere((f) => f.id == before);
    data.folders.insert(place < 0 ? data.folders.length : place, folder);
    data.changed();
    return () async {
      data.folders
        ..clear()
        ..addAll(kept);
      data.changed();
    };
  }

  void _move(Set<String> planIds, String? folderId) {
    for (var i = 0; i < data.plans.length; i++) {
      final plan = data.plans[i];
      if (!planIds.contains(plan.id)) continue;
      data.plans[i] = WorkoutPlan(
        id: plan.id,
        name: plan.name,
        style: plan.style,
        color: plan.color,
        coverImage: plan.coverImage,
        exercises: plan.exercises,
        folderId: folderId,
      );
    }
    data.changed();
  }
}

/// [exercise] with its [usual] sets, or else 3 sets of 10 or 10 minutes, and
/// with the best weight of last time.
// policy: allow-public-api new plans and running workouts share it.
PlannedExercise plannedExercise(
  SampleData data,
  ExerciseInfo exercise, {
  bool usual = true,
}) {
  var best = 0.0;
  for (final set in data.lastSets(exercise.id)) {
    if (set.kg > best) best = set.kg;
  }
  final rest = data.profile?.restSeconds ?? 120;
  final level = exercise.logsLevel ? 5 : 0;
  final starts = usual
      ? usualSets(
          exercise,
          history: data.history,
          today: data.now(),
          usualRest: rest,
          plans: data.plans,
          kg: best,
          newLevel: level,
        )
      : (sets: plainSets(exercise, kg: best, level: level), restSeconds: rest);
  return PlannedExercise(
    id: data.nextId('planned'),
    exercise: exercise,
    restSeconds: starts.restSeconds,
    sets: starts.sets,
  );
}

/// The ready-made workouts: name and exercises.
// policy: allow-public-api the content of the starter plans.
const sampleStarters = <StarterPlan, List<(String, List<String>)>>{
  StarterPlan.pushPullLegs: [
    (
      'Push day',
      ['Bench press', 'Overhead press', 'Incline dumbbell', 'Lateral raise'],
    ),
    ('Pull day', ['Barbell row', 'Lat pulldown', 'Face pull', 'Hammer curl']),
    (
      'Leg day',
      ['Front squat', 'Romanian deadlift', 'Leg press', 'Calf raise'],
    ),
  ],
  StarterPlan.fullBody: [
    ('Full body A', ['Front squat', 'Bench press', 'Barbell row']),
    ('Full body B', ['Romanian deadlift', 'Overhead press', 'Lat pulldown']),
  ],
  StarterPlan.upperLower: [
    ('Upper body', ['Bench press', 'Barbell row', 'Overhead press']),
    ('Lower body', ['Front squat', 'Romanian deadlift', 'Calf raise']),
  ],
};

// policy: allow-public-api one of the sample stores.
class SampleHistoryStore extends SampleStore implements HistoryStore {
  SampleHistoryStore(super.data);

  @override
  List<PastWorkout> get workouts => List.unmodifiable(data.history);

  @override
  Future<void> correctSets(
    String workoutId,
    String pastExerciseId,
    List<SetEntry> sets,
  ) async {
    data.command();
    _replace(
      workoutId,
      (workout) => copyPastWorkout(
        workout,
        exercises: [
          for (final exercise in workout.exercises)
            exercise.id == pastExerciseId
                ? copyPastExercise(exercise, sets)
                : exercise,
        ],
      ),
    );
  }

  @override
  Future<void> saveMood(String workoutId, {int? mood, String note = ''}) async {
    data.command();
    _replace(
      workoutId,
      (workout) => PastWorkout(
        id: workout.id,
        planId: workout.planId,
        name: workout.name,
        style: workout.style,
        color: workout.color,
        coverImage: workout.coverImage,
        startedAt: workout.startedAt,
        minutes: workout.minutes,
        exercises: workout.exercises,
        mood: mood,
        note: note,
      ),
    );
  }

  @override
  Future<void> saveMinutes(String workoutId, int minutes) async {
    data.command();
    _replace(
      workoutId,
      (workout) => PastWorkout(
        id: workout.id,
        planId: workout.planId,
        name: workout.name,
        style: workout.style,
        color: workout.color,
        coverImage: workout.coverImage,
        startedAt: workout.startedAt,
        minutes: minutes,
        exercises: workout.exercises,
        mood: workout.mood,
        note: workout.note,
      ),
    );
  }

  @override
  Future<Undo> delete(String workoutId) async {
    data.command();
    final index = data.history.indexWhere((w) => w.id == workoutId);
    final workout = data.history.removeAt(index);
    data.changed();
    return () async {
      data.addWorkout(workout);
      data.changed();
    };
  }

  void _replace(String id, PastWorkout Function(PastWorkout) change) {
    final index = data.history.indexWhere((w) => w.id == id);
    data.history[index] = change(data.history[index]);
    data.changed();
  }
}

// policy: allow-public-api one of the sample stores.
class SampleBackupStore implements BackupStore {
  SampleBackupStore(this.data, [this.phone]);
  final SampleData data;
  final PhoneStore? phone;

  @override
  Future<BackupResult> save() async {
    data.command();
    await phone?.noteBackup();
    return BackupResult.done;
  }

  @override
  Future<BackupResult> restore() async {
    data.command();
    return BackupResult.done;
  }

  @override
  Future<({BackupResult result, OpenBackup? backup})> open() async =>
      (result: BackupResult.done, backup: _SampleOpenBackup(data));
}

/// Shows the sheet of a backup, and changes nothing.
class _SampleOpenBackup implements OpenBackup {
  _SampleOpenBackup(this.data);
  final SampleData data;

  @override
  BackupContents get contents => BackupContents(
    onlyInBackup: 214,
    onlyOnPhone: data.history.length,
    bodyWeights: 31,
    ownExercises: 2,
    plans: const ['Push day', 'Legs'],
    savedAt: DateTime(2026, 12, 3),
  );

  @override
  Future<Undo?> add() async {
    data.command();
    return () async => data.command();
  }

  @override
  Future<BackupResult> replace() async {
    data.command();
    return BackupResult.done;
  }

  @override
  Future<void> close() async {}
}

// policy: allow-public-api the sample stores copy the immutable types.
WorkoutPlan copyPlan(
  WorkoutPlan plan, {
  String? id,
  String? name,
  List<PlannedExercise>? exercises,
  DateTime? lastDone,
}) => WorkoutPlan(
  id: id ?? plan.id,
  name: name ?? plan.name,
  style: plan.style,
  color: plan.color,
  coverImage: plan.coverImage,
  exercises: List.unmodifiable(exercises ?? plan.exercises),
  folderId: plan.folderId,
  lastDone: lastDone ?? plan.lastDone,
);

// policy: allow-public-api the sample stores copy the immutable types.
PastWorkout copyPastWorkout(
  PastWorkout workout, {
  required List<PastExercise> exercises,
}) => PastWorkout(
  id: workout.id,
  planId: workout.planId,
  name: workout.name,
  style: workout.style,
  color: workout.color,
  coverImage: workout.coverImage,
  startedAt: workout.startedAt,
  minutes: workout.minutes,
  exercises: List.unmodifiable(exercises),
  mood: workout.mood,
  note: workout.note,
);

// policy: allow-public-api the sample stores copy the immutable types.
PastExercise copyPastExercise(PastExercise exercise, List<SetEntry> sets) =>
    PastExercise(
      id: exercise.id,
      exercise: exercise.exercise,
      sets: List.unmodifiable(sets),
      restSeconds: exercise.restSeconds,
      plannedSets: exercise.plannedSets,
    );
