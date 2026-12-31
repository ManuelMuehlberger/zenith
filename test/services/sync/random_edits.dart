import 'dart:math';

import 'package:zenith/constants/app_constants.dart';
import 'package:zenith/domain/set_kind.dart';
import 'package:zenith/models/exercise.dart';
import 'package:zenith/models/gym.dart';
import 'package:zenith/models/muscle_group.dart';
import 'package:zenith/models/user_data.dart';
import 'package:zenith/models/workout.dart';
import 'package:zenith/models/workout_achievement.dart';
import 'package:zenith/models/workout_exercise.dart';
import 'package:zenith/models/workout_folder.dart';
import 'package:zenith/models/workout_set.dart';
import 'package:zenith/models/workout_template.dart';
import 'package:zenith/services/dao/exercise_dao.dart';
import 'package:zenith/services/dao/gym_dao.dart';
import 'package:zenith/services/dao/plan_dao.dart';
import 'package:zenith/services/dao/user_dao.dart';
import 'package:zenith/services/dao/weight_entry_dao.dart';
import 'package:zenith/services/dao/workout_achievement_dao.dart';
import 'package:zenith/services/dao/workout_dao.dart';
import 'package:zenith/services/dao/workout_exercise_dao.dart';
import 'package:zenith/services/dao/workout_folder_dao.dart';

import 'sync_phones.dart';

/// What a person was told is done, apart from what the sync knows. The answer
/// at the end is checked against it.
class Diary {
  /// The finished workouts, each with the texts of its sets by exercise.
  final finished = <String, Map<String, String>>{};

  /// What each exercise of a workout was ever changed to.
  final corrected = <String, Set<String>>{};
  final removedEntries = <String>{};
  final deleted = <String>{};
}

/// Changes made with the real DAOs, chosen by chance. The same random numbers
/// make the same changes.
class RandomEdits {
  RandomEdits(this.random, this.diary, this.now);

  final Random random;
  final Diary diary;
  final DateTime Function() now;
  final _undos = <TestPhone, List<Future<void> Function()>>{};

  String id() => [
    for (var i = 0; i < 4; i++)
      random.nextInt(1 << 32).toRadixString(16).padLeft(8, '0'),
  ].join('-');
  bool _chance(double share) => random.nextDouble() < share;
  T? _one<T>(List<T> from) =>
      from.isEmpty ? null : from[random.nextInt(from.length)];

  static const kinds = [
    'plan',
    'plan',
    'renamePlan',
    'movePlan',
    'orderPlan',
    'changePlan',
    'changePlan',
    'savePlanAgain',
    'copyPlan',
    'deletePlan',
    'undo',
    'folder',
    'moveFolder',
    'removeFolder',
    'start',
    'finish',
    'finish',
    'correct',
    'mood',
    'minutes',
    'award',
    'deleteWorkout',
    'exercise',
    'changeExercise',
    'deleteExercise',
    'plates',
    'weight',
    'profile',
    'raw',
  ];

  Future<String> change(TestPhone phone, [String? kind]) async {
    final what = kind ?? _one(kinds)!;
    await phone.run(() => _do(phone, what));
    return what;
  }

  Future<void> _do(TestPhone phone, String what) async {
    switch (what) {
      case 'plan' ||
          'renamePlan' ||
          'movePlan' ||
          'orderPlan' ||
          'changePlan' ||
          'savePlanAgain' ||
          'copyPlan' ||
          'deletePlan':
        await _changePlans(phone, what);
      case 'folder' || 'moveFolder' || 'removeFolder':
        await _changeFolders(phone, what);
      case 'start' ||
          'finish' ||
          'correct' ||
          'mood' ||
          'minutes' ||
          'award' ||
          'deleteWorkout':
        await _changeWorkouts(phone, what);
      case 'undo':
        final undos = _undos[phone] ?? [];
        if (undos.isNotEmpty) await undos.removeLast()();
      default:
        await _changeRest(phone, what);
    }
  }

  Future<String> _slug(TestPhone phone) async {
    final rows = await phone.db.query(
      'Exercise',
      columns: ['slug'],
      where: 'isArchived = 0 OR isArchived IS NULL',
      orderBy: 'slug',
    );
    return _one(rows)!['slug']! as String;
  }

  Future<WorkoutExercise> _entry(
    TestPhone phone, {
    String? plan,
    String? workout,
    int index = 0,
    String? as,
  }) async {
    final id = as ?? this.id();
    return WorkoutExercise(
      id: id,
      workoutTemplateId: plan,
      workoutId: workout,
      exerciseSlug: await _slug(phone),
      notes: _chance(.2) ? 'n${random.nextInt(9)}' : null,
      orderIndex: index,
      topReps: _chance(.2) ? 12 : null,
      sets: [
        for (var i = 0; i < 1 + random.nextInt(3); i++)
          _set(id, i, isDone: workout != null),
      ],
    );
  }

  WorkoutSet _set(String entry, int index, {required bool isDone}) =>
      WorkoutSet(
        id: id(),
        workoutExerciseId: entry,
        setIndex: index,
        targetReps: random.nextInt(12),
        targetWeight: random.nextInt(200) / 2,
        targetRestSeconds: 120,
        actualReps: isDone ? random.nextInt(12) : null,
        actualWeight: isDone ? random.nextInt(200) / 2 : null,
        isCompleted: isDone,
        kind: SetKind.values[random.nextInt(SetKind.values.length)],
      );

  Future<void> _changePlans(TestPhone phone, String what) async {
    final dao = PlanDao();
    final folders = await WorkoutFolderDao().getAllWorkoutFoldersOrdered();
    if (what == 'plan') {
      final id = this.id();
      final template = WorkoutTemplate(
        id: id,
        name: 'p${random.nextInt(99)}',
        folderId: _chance(.5) ? _one(folders)?.id : null,
      );
      await dao.save([
        (
          template: template,
          exercises: [
            for (var i = 0; i < random.nextInt(4); i++)
              await _entry(phone, plan: id, index: i),
          ],
        ),
      ]);
      return;
    }
    final plans = await dao.readAll();
    final plan = _one(plans);
    if (plan == null) return;
    final id = plan.template.id;
    switch (what) {
      case 'renamePlan':
        await dao.save([
          (
            template: plan.template.copyWith(name: 'p${random.nextInt(99)}'),
            exercises: plan.exercises,
          ),
        ]);
      case 'movePlan':
        _remember(
          phone,
          await dao.movePlan(
            id,
            folderId: _chance(.5) ? _one(folders)?.id : null,
            before: _chance(.5) ? _one(plans)?.template.id : null,
          ),
        );
      case 'savePlanAgain':
        await dao.save([plan]);
      case 'orderPlan':
        final order = [...plan.exercises]..shuffle(random);
        await _saveExercises(plan, order);
      case 'changePlan':
        await _saveExercises(plan, await _otherExercises(phone, plan));
      case 'copyPlan':
        // By hand, as the app gives a copy ids that a seed cannot repeat.
        final copy = this.id();
        await dao.save([
          (
            template: WorkoutTemplate(
              id: copy,
              name: 'copy',
              folderId: plan.template.folderId,
            ),
            exercises: [
              for (final (index, _) in plan.exercises.indexed)
                await _entry(phone, plan: copy, index: index),
            ],
          ),
        ]);
      case 'deletePlan':
        _remember(phone, await dao.delete(id));
    }
  }

  Future<List<WorkoutExercise>> _otherExercises(
    TestPhone phone,
    StoredPlan plan,
  ) async {
    final exercises = [...plan.exercises];
    final at = exercises.isEmpty ? 0 : random.nextInt(exercises.length);
    if (exercises.isEmpty || _chance(.4)) {
      exercises.add(await _entry(phone, plan: plan.template.id));
    } else if (_chance(.3)) {
      exercises.removeAt(at);
    } else {
      // The app gives the sets of a changed exercise new ids.
      final old = exercises[at];
      exercises[at] = (await _entry(
        phone,
        plan: plan.template.id,
        as: old.id,
      )).copyWith(exerciseSlug: old.exerciseSlug);
    }
    return exercises;
  }

  Future<void> _saveExercises(StoredPlan plan, List<WorkoutExercise> order) =>
      PlanDao().save([
        (
          template: plan.template,
          exercises: [
            for (final (index, exercise) in order.indexed)
              exercise.copyWith(orderIndex: index),
          ],
        ),
      ]);

  void _remember(TestPhone phone, Future<void> Function() undo) =>
      (_undos[phone] ??= []).add(undo);

  Future<void> _changeFolders(TestPhone phone, String what) async {
    final dao = WorkoutFolderDao();
    final folders = await dao.getAllWorkoutFoldersOrdered();
    final folder = _one(folders);
    if (what == 'folder') {
      if (folder != null && _chance(.4)) {
        await dao.updateWorkoutFolder(
          WorkoutFolder(
            id: folder.id,
            name: 'f${random.nextInt(9)}',
            orderIndex: folder.orderIndex,
          ),
        );
        return;
      }
      await dao.insert(
        WorkoutFolder(
          id: id(),
          name: 'f${random.nextInt(9)}',
          orderIndex: folders.length,
        ),
      );
    } else if (folder != null) {
      _remember(
        phone,
        what == 'moveFolder'
            ? await PlanDao().moveFolder(folder.id, before: _one(folders)!.id)
            : await PlanDao().removeFolder(folder.id),
      );
    }
  }

  Future<void> _changeWorkouts(TestPhone phone, String what) async {
    final dao = WorkoutDao();
    if (what == 'start') {
      if ((await dao.getInProgressWorkouts()).isEmpty && _chance(.5)) {
        await dao.saveWithExercises(await _workout(phone, isDone: false));
      }
      return;
    }
    if (what == 'finish') return _finish(phone);
    final done = await dao.getWorkoutsByStatus(WorkoutStatus.completed);
    final workout = _one(done..sort((a, b) => a.id.compareTo(b.id)));
    if (workout == null) return;
    switch (what) {
      case 'mood':
        await dao.saveMood(
          workout.id,
          mood: random.nextInt(5),
          note: _chance(.5) ? 'note ${random.nextInt(9)}' : '',
        );
      case 'minutes':
        await dao.saveMinutes(workout.id, 10 + random.nextInt(90));
      case 'award':
        await WorkoutAchievementDao().replaceAchievementsForWorkout(
          workout.id,
          [for (var i = 0; i < random.nextInt(3); i++) _award(workout.id, i)],
        );
      case 'correct':
        await _correct(phone, workout.id);
      case 'deleteWorkout':
        if (!_chance(.3)) return;
        diary.deleted.add(workout.id);
        final undo = await dao.deleteWithUndo(workout.id);
        // It counts as deleted from now on, also after the undo: another phone
        // can have deleted it for good since.
        _remember(phone, undo);
    }
  }

  WorkoutAchievement _award(String workout, int index) => WorkoutAchievement(
    id: id(),
    workoutId: workout,
    ruleId: 'rule$index',
    type: WorkoutAchievementType.values.first,
    title: 'Title',
    reason: 'Reason ${random.nextInt(9)}',
    earnedAt: now(),
  );

  Future<Workout> _workout(TestPhone phone, {required bool isDone}) async {
    final id = this.id();
    final plan = _one(await PlanDao().readAll());
    return Workout(
      id: id,
      name: plan?.template.name ?? 'Free',
      templateId: plan?.template.id,
      status: isDone ? WorkoutStatus.completed : WorkoutStatus.inProgress,
      startedAt: now(),
      completedAt: isDone ? now().add(const Duration(hours: 1)) : null,
      exercises: [
        for (var i = 0; i < 1 + random.nextInt(3); i++)
          await _entry(phone, workout: id, index: i),
      ],
    );
  }

  Future<void> _finish(TestPhone phone) async {
    final dao = WorkoutDao();
    final running = (await dao.getInProgressWorkouts()).firstOrNull;
    final Workout workout;
    if (running == null) {
      workout = await _workout(phone, isDone: true);
    } else {
      workout = running.copyWith(
        status: WorkoutStatus.completed,
        completedAt: now(),
        exercises: await WorkoutExerciseDao().getWithSetsByWorkoutIds([
          running.id,
        ]),
      );
    }
    await dao.saveWithExercises(workout);
    await noteFinished(phone, workout.id);
  }

  Future<void> noteFinished(TestPhone phone, String workout) async {
    diary.finished[workout] = await setsOf(phone, workout);
  }

  /// The texts of the sets of a workout by exercise, read without the sync.
  static Future<Map<String, String>> setsOf(
    TestPhone phone,
    String workout,
  ) async {
    final rows = await phone.db.rawQuery(
      'SELECT e.id AS entry, e.exerciseSlug, s.actualReps, s.actualWeight, '
      's.isCompleted, s.kind FROM WorkoutExercise e '
      'JOIN WorkoutSet s ON s.workoutExerciseId = e.id '
      'WHERE e.workoutId = ? ORDER BY e.id, s.setIndex, s.rowid',
      [workout],
    );
    final result = <String, String>{};
    for (final row in rows) {
      result.update(
        row['entry']! as String,
        (text) => '$text, ${_said(row)}',
        ifAbsent: () => _said(row),
      );
    }
    return result;
  }

  static String _said(Map<String, Object?> row) =>
      '${row['exerciseSlug']} ${row['actualReps']} x ${row['actualWeight']} '
      '${row['kind']} ${row['isCompleted']}';

  Future<void> _correct(TestPhone phone, String workout) async {
    final dao = WorkoutExerciseDao();
    final entries = await dao.getWithSetsByWorkoutIds([workout]);
    final entry = _one(entries..sort((a, b) => a.id.compareTo(b.id)));
    if (entry == null) return;
    // The app removes an exercise without sets, as after a mistake.
    final removes = entry.sets.isEmpty || entry.sets.length == 1 && _chance(.1);
    if (removes) diary.removedEntries.add(entry.id);
    await dao.changeSets(
      workout,
      entry.id,
      (sets) => removes
          ? const []
          : [
              for (final set in sets)
                _chance(.5)
                    ? set.copyWith(actualReps: random.nextInt(20))
                    : set,
            ],
    );
    final now = await setsOf(phone, workout);
    if (now[entry.id] case final text?) {
      (diary.corrected[entry.id] ??= {}).add(text);
    }
  }

  Future<void> _changeRest(TestPhone phone, String what) async {
    switch (what) {
      case 'exercise' || 'changeExercise' || 'deleteExercise':
        await _changeExercises(phone, what);
      case 'plates':
        await ExerciseDao().setLoadsPlates(await _slug(phone), _chance(.5));
      case 'weight':
        final user = (await UserDao().getAll()).firstOrNull;
        if (user == null) return;
        await WeightEntryDao().replaceDay(
          user.id,
          WeightEntry(
            id: id(),
            timestamp: now().subtract(Duration(days: random.nextInt(5))),
            value: 60 + random.nextInt(80) / 2,
          ),
        );
      case 'profile':
        await _changeProfile();
      case 'raw':
        // Written around all the DAOs, as an upgrade does.
        await phone.db.rawUpdate(
          'UPDATE WorkoutTemplate SET notes = ? WHERE rowid % 3 = ?',
          ['raw ${random.nextInt(9)}', random.nextInt(3)],
        );
    }
  }

  Future<void> _changeProfile() async {
    final user = (await UserDao().getAll()).firstOrNull;
    final dao = UserDao();
    if (user == null) return;
    final gym = await dao.readGym();
    await dao.saveWithWeightHistory(
      user.copyWith(
        weeklyGoal: 1 + random.nextInt(6),
        restSeconds: 30 * random.nextInt(9),
      ),
    );
    if (!_chance(.5)) return;
    await const GymDao().write(
      await dao.database,
      Gym(
        platesOffKg: gym.platesOffKg,
        dumbbellsKg: _chance(.5) ? const [5, 7.5] : gym.dumbbellsKg,
        highestLevel: 5 + random.nextInt(20),
      ),
    );
  }

  Future<void> _changeExercises(TestPhone phone, String what) async {
    final dao = ExerciseDao();
    if (what == 'exercise') {
      final id = this.id();
      await dao.createCustomExercise(
        exerciseNamed('custom-sled-${id.substring(0, 8)}', 'Sled'),
      );
      return;
    }
    final own = [
      for (final exercise in await dao.getAllExercises())
        if (exercise.isCustom) exercise,
    ]..sort((a, b) => a.slug.compareTo(b.slug));
    final exercise = _one(own);
    if (exercise == null) return;
    if (what == 'deleteExercise') {
      _remember(phone, await PlanDao().archiveExercise(exercise.slug));
      return;
    }
    await dao.updateExercise(
      _chance(.5)
          ? exerciseNamed(exercise.slug, 'e${random.nextInt(9)}')
          : exerciseNamed(
              exercise.slug,
              exercise.name,
              equipment: 'q${random.nextInt(9)}',
              loadsPlates: _chance(.5),
            ),
    );
  }
}

Exercise exerciseNamed(
  String slug,
  String name, {
  String equipment = 'Barbell',
  bool loadsPlates = false,
}) => Exercise(
  slug: slug,
  name: name,
  primaryMuscleGroup: MuscleGroup.values.first,
  secondaryMuscleGroups: const [],
  instructions: const ['Push'],
  equipment: equipment,
  image: '',
  animation: '',
  isCustom: true,
  loadsPlates: loadsPlates,
);

Future<void> setUpProfile(TestPhone phone, [String name = 'Alex']) => phone.run(
  () => UserDao().saveWithWeightHistory(
    UserData(
      id: 'user-${phone.name}',
      name: name,
      units: Units.metric,
      weightHistory: const [],
      createdAt: DateTime(2026),
    ),
  ),
);
