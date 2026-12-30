import 'package:zenith/domain/weight_way.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/constants/app_constants.dart';
import 'package:zenith/models/user_data.dart';
import 'package:zenith/models/workout.dart';
import 'package:zenith/models/workout_achievement.dart';
import 'package:zenith/models/workout_exercise.dart';
import 'package:zenith/services/dao/workout_dao.dart';
import 'package:zenith/services/exercise_service.dart';
import 'package:zenith/services/user_service.dart';
import 'package:zenith/services/workout_service.dart';
import 'package:zenith/services/workout_session_service.dart';

import '../helpers/test_database.dart';
import 'package:zenith/domain/set_kind.dart';

/// Starting, restoring, finishing and discarding a workout.
void main() {
  useTestDatabase();

  final service = WorkoutSessionService.instance;

  setUp(() async {
    await WorkoutService.instance.loadData();
  });

  tearDown(() => service.clearActiveSession());

  Workout plan(List<WorkoutExercise> exercises, {String name = 'Push'}) =>
      Workout(id: 'plan', name: name, exercises: exercises);

  Workout twoExercises() => plan([
    exerciseWith([goal(10, 60), goal(8, 70)]),
    exerciseWith([goal(5, 100)], slug: 'deadlift'),
  ]);

  Future<void> tick(int exercise, int set) {
    final target = service.currentSession!.exercises[exercise];
    final planned = target.sets[set];
    // Logging takes the first open set, which the tests tick in order.
    expect(target.sets.indexWhere((open) => !open.isCompleted), set);
    return service.logSet(target.id, (
      reps: planned.targetReps,
      weight: planned.targetWeight,
      durationSeconds: planned.targetDurationSeconds,
      difficulty: planned.targetDifficulty,
    ));
  }

  Future<Workout> stored(String id) async =>
      (await WorkoutDao().getWorkoutById(id))!;

  test('a workout with a deleted exercise still shows its name', () async {
    await ExerciseService.instance.loadExercises();
    final created = await ExerciseService.instance.createCustomExercise(
      name: 'Wall Sit',
      primaryMuscleGroup: 'Quads',
      secondaryMuscleGroups: const [],
      instructions: const [],
      equipment: 'None',
      image: '',
      isBodyWeightExercise: true,
    );
    await ExerciseService.instance.deleteCustomExercise(created);

    final session = await service.startWorkout(
      completedWorkout(
        DateTime(2026, 6, 1),
        exercises: [
          exerciseWith([goal(10, 0)], slug: created.slug),
        ],
      ),
    );

    expect(session.exercises.single.exerciseDetail?.name, 'Wall Sit');
  });

  group('starting', () {
    test('copies the plan under new ids and leaves the plan alone', () async {
      final template = twoExercises();

      final session = await service.startWorkout(template);

      expect(session.status, WorkoutStatus.inProgress);
      expect((session.name, session.templateId), ('Push', 'plan'));
      final [first, second] = session.exercises;
      expect(
        [first.exerciseSlug, second.exerciseSlug],
        ['bench-press', 'deadlift'],
      );
      expect(first.id, isNot(template.exercises.first.id));
      expect(first.workoutId, session.id);
      expect(first.sets.map((set) => set.targetWeight), [60, 70]);
      expect(first.sets.map((set) => set.workoutExerciseId).toSet(), {
        first.id,
      });
      expect(await countRows('WorkoutSet'), 3);
    });

    test('a free workout starts empty', () async {
      final session = await service.startFreeWorkout();

      expect(session.exercises, isEmpty);
      expect(session.templateId, isNull);
      expect(service.hasActiveSession, isTrue);
    });

    test('keeps the own cover picture of its template', () async {
      final template = twoExercises().copyWith(coverImage: 'cover_a.jpg');

      final session = await service.startWorkout(template);

      expect(session.coverImage, 'cover_a.jpg');
    });

    test('replaces a workout in which nothing was completed', () async {
      await service.startWorkout(twoExercises());

      final session = await service.startWorkout(plan([], name: 'New'));

      expect(service.currentSession!.id, session.id);
      expect(await countRows('Workout'), 1);
      expect(await countRows('WorkoutExercise'), 0);
      expect(await countRows('WorkoutSet'), 0);
    });

    test('is refused while the running workout has completed sets', () async {
      final running = await service.startWorkout(twoExercises());
      await tick(0, 0);

      await expectLater(
        service.startFreeWorkout(),
        throwsA(isA<WorkoutInProgressException>()),
      );

      expect(service.currentSession!.id, running.id);
      expect(await countRows('WorkoutSet', 'isCompleted = 1'), 1);
    });

    test('keeps the running workout if the new one cannot be saved', () async {
      final running = await service.startWorkout(twoExercises());
      await failWritesTo('WorkoutSet');

      await expectLater(service.startWorkout(twoExercises()), throwsException);

      expect(service.currentSession!.id, running.id);
      expect(await countRows('Workout'), 1);
      expect(await countRows('WorkoutSet'), 3);
    });
  });

  group('restoring', () {
    test('a read that fails is told when asked for', () async {
      await dropTable('Workout');

      await expectLater(service.reloadActiveSession(), throwsException);
      await service.loadActiveSession();
      expect(service.hasActiveSession, isFalse);
    });

    Future<void> restart() async {
      await service.clearActiveSession();
      await service.loadActiveSession();
    }

    test('continues at the first open set with everything entered', () async {
      final session = await service.startWorkout(twoExercises());
      await tick(0, 0);
      await tick(0, 1);

      await restart();

      final restored = service.currentSession!;
      expect(restored.id, session.id);
      expect(restored.completedSets, 2);
      expect(restored.exercises.last.exerciseDetail?.slug, 'deadlift');
      expect((service.currentExerciseIndex, service.currentSetIndex), (1, 0));
    });

    test('an empty workout is restored', () async {
      final session = await service.startFreeWorkout();

      await restart();

      expect(service.currentSession!.id, session.id);
    });

    test('picks the newest of several unfinished workouts', () async {
      for (final (id, day) in [('old', 1), ('new', 3), ('middle', 2)]) {
        await WorkoutDao().insert(
          Workout(
            id: id,
            name: id,
            status: WorkoutStatus.inProgress,
            startedAt: DateTime(2026, 6, day),
          ),
        );
      }

      await service.loadActiveSession();

      expect(service.currentSession!.id, 'new');
    });

    test('ignores completed workouts', () async {
      await WorkoutDao().insert(completedWorkout(DateTime(2026, 6)));

      await service.loadActiveSession();

      expect(service.currentSession, isNull);
    });
  });

  group('changing', () {
    test('a copied weight can be kept as entered', () async {
      await service.startWorkout(twoExercises());
      final exercise = service.currentSession!.exercises.first;
      for (var i = 0; i < 2; i++) {
        await service.logSet(exercise.id, (
          reps: 5,
          weight: 42.5,
          durationSeconds: null,
          difficulty: null,
        ));
      }

      await service.addSet(exercise.id, kind: SetKind.warmUp);
      await service.addSet(
        exercise.id,
        kind: SetKind.windDown,
        keepLifted: true,
      );

      final sets = service.currentSession!.exercises.first.sets;
      final kept = [
        for (final kind in [SetKind.warmUp, SetKind.windDown])
          sets.firstWhere((set) => set.kind == kind).changedWeight,
      ];
      expect(kept, [null, 42.5]);
    });

    test('a change that cannot be saved is not shown either', () async {
      await service.startWorkout(twoExercises());
      final exercise = service.currentSession!.exercises.first;
      await failWritesTo('WorkoutSet');
      await failWritesTo('Workout', operation: 'UPDATE');

      await expectLater(service.addSet(exercise.id), throwsException);

      expect(service.currentSession!.exercises.first.sets, hasLength(2));
      expect(await countRows('WorkoutSet'), 3);
    });

    test('the same exercise can be added twice at once', () async {
      await service.startFreeWorkout();
      const target = (
        reps: 10,
        weight: 0.0,
        restSeconds: 120,
        durationSeconds: null,
        difficulty: null,
        kind: SetKind.normal,
      );

      await Future.wait([
        service.addPlannedExercise('bench-press', [target]),
        service.addPlannedExercise('bench-press', [target]),
      ]);

      expect(await countRows('WorkoutExercise'), 2);
      expect(await countRows('WorkoutSet'), 2);
    });

    test('changes to something that is gone are ignored', () async {
      final session = await service.startWorkout(twoExercises());

      const values = (
        reps: 1,
        weight: null,
        durationSeconds: null,
        difficulty: null,
      );
      await service.correctSet('gone', 'gone', values);
      await service.correctSet(session.exercises.first.id, 'gone', values);
      await service.addSet('gone');
      await service.removeExercise('gone');

      expect(service.currentSession, same(session));
    });

    test('nothing happens without a running workout', () async {
      await service.addSet('any');

      expect(service.currentSession, isNull);
      await expectLater(service.completeWorkout(), throwsException);
    });
  });

  group('removing a set', () {
    test('takes the last open one out, and puts it back', () async {
      await service.startWorkout(twoExercises());
      final exercise = service.currentSession!.exercises.first;

      final removed = await service.removeSet(exercise.id);

      expect(service.currentSession!.exercises.first.sets, hasLength(1));
      expect(await countRows('WorkoutSet'), 2);
      await service.restoreSet(removed!);
      // A second time changes nothing.
      await service.restoreSet(removed);
      expect(
        service.currentSession!.exercises.first.sets.map((set) => set.id),
        exercise.sets.map((set) => set.id),
      );
      expect(await countRows('WorkoutSet'), 3);
    });

    test('takes a logged set by its id and puts it back', () async {
      await service.startWorkout(twoExercises());
      await tick(0, 0);
      final exercise = service.currentSession!.exercises.first;

      final removed = await service.removeSet(
        exercise.id,
        setId: exercise.sets.first.id,
      );

      expect(removed!.set.isCompleted, isTrue);
      expect(await countRows('WorkoutSet', 'isCompleted = 1'), 0);
      await service.restoreSet(removed);
      expect(await countRows('WorkoutSet', 'isCompleted = 1'), 1);
    });

    test('stores what was entered ahead, not for a logged set', () async {
      await service.startWorkout(twoExercises());
      await tick(0, 0);
      final exercise = service.currentSession!.exercises.first;

      for (final set in exercise.sets) {
        await service.changeSet(exercise.id, set.id, weight: 40, reps: 5);
      }
      await service.changeSet(exercise.id, exercise.sets.last.id, weight: 45);
      await service.clearActiveSession();
      await service.loadActiveSession();

      final sets = service.currentSession!.exercises.first.sets;
      expect([for (final s in sets) s.changedWeight], [null, 45]);
      expect([for (final s in sets) s.changedReps], [null, 5]);
    });

    test('does nothing to the only set', () async {
      await service.startWorkout(twoExercises());
      final exercise = service.currentSession!.exercises.last;

      expect(await service.removeSet(exercise.id), isNull);
      expect(await service.removeSet('gone'), isNull);
      expect(await countRows('WorkoutSet'), 3);
    });
  });

  group('completing', () {
    final startedAt = DateTime(2026, 6, 1, 12);

    Future<void> startAt(DateTime time) async {
      final session = await service.startWorkout(twoExercises());
      service.currentSession = session.copyWith(startedAt: time);
    }

    test('stores the workout, its details and its achievements', () async {
      await startAt(startedAt);
      const duration = Duration(minutes: 1, seconds: 3);

      final completed = await service.completeWorkout(
        notes: 'Good',
        mood: 4,
        durationOverride: duration,
      );

      final workout = await stored(completed.id);
      expect(workout.status, WorkoutStatus.completed);
      expect(workout.completedAt, startedAt.add(duration));
      expect((workout.notes, workout.mood), ('Good', 4));
      expect(
        completed.achievements.map((achievement) => achievement.type),
        contains(WorkoutAchievementType.firstWorkout),
      );
      expect(
        WorkoutService.instance.workouts.single.achievements,
        hasLength(completed.achievements.length),
      );
      expect(service.currentSession, isNull);
    });

    test('rounds the measured duration up to a full minute', () async {
      final start = DateTime.now().subtract(const Duration(seconds: 90));
      await startAt(start);

      final completed = await service.completeWorkout();

      expect(completed.completedAt, start.add(const Duration(minutes: 2)));
    });

    test('never ends before it started', () async {
      final start = DateTime.now().add(const Duration(hours: 1));
      await startAt(start);

      expect((await service.completeWorkout()).completedAt, start);
    });

    test('records the weight at the time the workout ended', () async {
      await UserService.instance.saveUserProfile(
        UserData(
          name: 'Test',
          units: Units.metric,
          weightHistory: const [],
          createdAt: startedAt,
        ),
      );
      await startAt(startedAt);

      final completed = await service.completeWorkout(
        durationOverride: const Duration(minutes: 15),
        postWorkoutWeight: 74.5,
      );

      final entry = UserService.instance.currentProfile!.weightHistory.single;
      expect((entry.value, entry.timestamp), (74.5, completed.completedAt));
    });

    test('succeeds even if achievements and weight cannot be saved', () async {
      UserService.instance.resetForTesting();
      await startAt(startedAt);
      await failWritesTo('WorkoutAchievement');

      final completed = await service.completeWorkout(postWorkoutWeight: 80);

      expect((await stored(completed.id)).status, WorkoutStatus.completed);
      expect(completed.achievements, isEmpty);
      expect(service.currentSession, isNull);
    });

    test('keeps the session if the workout itself cannot be saved', () async {
      await startAt(startedAt);
      await failWritesTo('Workout', operation: 'UPDATE');

      await expectLater(service.completeWorkout(), throwsException);

      expect(service.hasActiveSession, isTrue);
    });
  });

  group('discarding', () {
    test('removes everything the workout stored', () async {
      await service.startWorkout(twoExercises());
      await service.addSet(service.currentSession!.exercises.first.id);

      await service.clearActiveSession(deleteFromDb: true);

      expect(service.currentSession, isNull);
      for (final table in ['Workout', 'WorkoutExercise', 'WorkoutSet']) {
        expect(await countRows(table), 0, reason: table);
      }
    });

    test('keeps the workout stored unless told otherwise', () async {
      await service.startWorkout(twoExercises());

      await service.clearActiveSession();

      expect(await countRows('Workout'), 1);
    });
  });

  group('logging', () {
    const eight = (
      reps: 8,
      weight: 62.5,
      durationSeconds: null,
      difficulty: null,
    );

    test('stores the values and keeps what was planned', () async {
      final session = await service.startWorkout(twoExercises());
      final bench = session.exercises.first.id;

      final logged = await service.logSet(bench, eight);

      expect(logged!.hasOpenSets, isTrue);
      final stored = service.currentSession!.exercises.first.sets;
      expect(stored.map((set) => set.targetWeight), [60, 70]);
      expect(stored.map((set) => set.targetReps), [10, 8]);
      expect((service.currentExerciseIndex, service.currentSetIndex), (0, 1));
    });

    test('is ignored without an open set', () async {
      final session = await service.startWorkout(twoExercises());
      final deadlift = session.exercises.last.id;
      await service.logSet(deadlift, eight);

      expect(await service.logSet(deadlift, eight), isNull);
      expect(await service.logSet('gone', eight), isNull);
    });

    test('completing as before keeps the open sets', () async {
      await service.startWorkout(twoExercises());
      await tick(0, 0);

      await service.completeWorkout();

      expect(await countRows('WorkoutSet'), 3);
    });

    test('completing with completed sets only removes the others', () async {
      final session = await service.startWorkout(twoExercises());
      final [first, second] = session.exercises;
      final [open, done] = first.sets;
      service.currentSession = session.copyWith(
        exercises: [
          first.copyWith(sets: [open, done.copyWith(isCompleted: true)]),
          second,
        ],
      );

      final completed = await service.completeWorkout(onlyCompletedSets: true);

      expect(completed.exercises.single.sets.single.setIndex, 0);
      expect(await countRows('WorkoutExercise'), 1);
      expect(await countRows('WorkoutSet'), 1);
    });

    test('the last time of an exercise is its newest logged one', () async {
      for (final (id, day, weight) in [('a', 1, 40.0), ('b', 2, 50.0)]) {
        await WorkoutDao().saveWithExercises(
          completedWorkout(
            DateTime(2026, 6, day),
            id: id,
            exercises: [
              exerciseWith([done(5, weight)], workoutId: id),
              exerciseWith([done(3, weight + 5)], workoutId: id),
              exerciseWith([unticked(5, 90)], workoutId: id, slug: 'deadlift'),
            ],
          ),
        );
      }

      final last = await service.lastLoggedSets({'bench-press', 'deadlift'});

      expect(last.keys, ['bench-press']);
      expect(last['bench-press']!.map((set) => set.actualWeight), [50, 55]);
    });
  });

  test('a moved exercise is stored, finished ones stay above', () async {
    final template = Workout(
      name: 'Day',
      exercises: [
        for (final slug in ['bench-press', 'squat', 'deadlift'])
          exerciseWith([goal(8, 60)], slug: slug, templateId: 'day'),
      ],
    );
    final session = await service.startWorkout(template);
    final [bench, squat, deadlift] = [for (final e in session.exercises) e.id];
    await service.logSet(bench, (
      reps: 8,
      weight: 60,
      durationSeconds: null,
      difficulty: null,
    ));
    List<String> order() => [
      for (final e in service.currentSession!.exercises) e.id,
    ];
    String current() => order()[service.currentExerciseIndex];

    // Above the current squat, so it becomes the current one.
    await service.moveExercise(deadlift, 0);
    expect(order(), [bench, deadlift, squat]);
    expect(current(), deadlift);

    // Finished exercises do not move, and the current one can be put off.
    await service.moveExercise(bench, 2);
    await service.moveExercise(deadlift, 9);
    expect(order(), [bench, squat, deadlift]);
    expect(current(), deadlift);

    await service.clearActiveSession();
    await service.reloadActiveSession();
    expect(order(), [bench, squat, deadlift]);
    expect(
      service.currentSession!.exercises.first.sets.single.actualWeight,
      60,
    );
  });

  test('the last time of the same plan counts before a newer one', () async {
    for (final (id, day, weight, plan) in [
      ('own', 1, 40.0, 'push'),
      ('other', 2, 50.0, 'pull'),
    ]) {
      await WorkoutDao().saveWithExercises(
        completedWorkout(
          DateTime(2026, 6, day),
          id: id,
          exercises: [
            exerciseWith([done(5, weight)], workoutId: id),
          ],
        ).copyWith(templateId: plan),
      );
    }

    Future<double?> last(String? templateId) async {
      final sets = await service.lastLoggedSets({
        'bench-press',
      }, templateId: templateId);
      return sets['bench-press']!.single.actualWeight;
    }

    expect(await last('push'), 40);
    expect(await last('legs'), 50);
    expect(await last(null), 50);
  });

  test('what the sets start with is stored beside their goal', () async {
    final session = await service.startWorkout(twoExercises());

    await service.prefill(
      session.exercises.first.id,
      way: WeightWay.climbs,
      topReps: 12,
      starts: [(reps: 11, weight: 62.5), null],
    );
    await service.clearActiveSession();
    await service.loadActiveSession();

    final bench = service.currentSession!.exercises.first;
    expect((bench.weightWay, bench.topReps), (WeightWay.climbs, 12));
    expect([for (final set in bench.sets) set.reps], [11, 8]);
    expect([for (final set in bench.sets) set.weight], [62.5, 70]);
    expect([for (final set in bench.sets) set.targetReps], [10, 8]);
  });
}
