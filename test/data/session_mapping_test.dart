import 'package:zenith/domain/profile.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/data/session_mapping.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/models/workout.dart';
import 'package:zenith/models/workout_exercise.dart';
import 'package:zenith/models/workout_set.dart';

import '../helpers/test_database.dart';

const _bike = ExerciseInfo(
  id: 'stationary-bike',
  name: 'Stationary bike',
  kind: ExerciseKind.cardio,
  equipment: Equipment.machine,
);

void main() {
  test('a plan keeps its id, cover, rest and cardio values', () {
    final template = templateOfPlan(
      const WorkoutPlan(
        id: 'plan',
        name: 'Cardio day',
        style: CoverStyle.bloom,
        color: CoverColor.night,
        coverImage: 'cover_a.jpg',
        folderId: 'folder',
        exercises: [
          PlannedExercise(
            id: 'planned',
            exercise: _bike,
            sets: [SetEntry.cardio(seconds: 600, level: 0)],
            restSeconds: 45,
          ),
        ],
      ),
    );

    expect((template.id, template.folderId), ('plan', 'folder'));
    expect((template.coverStyle, template.coverColor), ('bloom', 'night'));
    expect(template.coverImage, 'cover_a.jpg');
    final set = template.exercises.single.sets.single;
    expect((set.targetDurationSeconds, set.targetRestSeconds), (600, 45));
    expect(set.targetDifficulty, isNull);
    expect((set.targetReps, set.targetWeight), (null, null));
  });

  test('a past exercise knows its rest and how many sets it had', () {
    final open = exerciseWith([done(8, 60), unticked(8, 60)]);
    final past = pastWorkoutOf(
      completedWorkout(
        DateTime(2026),
        id: 'w',
        exercises: [
          open.copyWith(
            sets: [
              for (final set in open.sets) set.copyWith(targetRestSeconds: 150),
            ],
          ),
        ],
      ),
      minutes: 30,
    ).exercises.single;

    // A set that was not finished is not among the logged ones.
    expect((past.sets.length, past.plannedSets, past.restSeconds), (1, 2, 150));
  });

  test('an exercise without details is shown under its slug', () {
    final past = pastWorkoutOf(
      Workout(
        name: 'Old',
        startedAt: DateTime(2026),
        exercises: [
          WorkoutExercise(
            workoutId: 'old',
            exerciseSlug: 'gone',
            sets: exerciseWith([done(5, 40)]).sets,
          ),
        ],
      ),
      minutes: 30,
    );

    final exercise = past.exercises.single.exercise;
    expect((exercise.name, exercise.kind), ('gone', ExerciseKind.strength));
    expect((past.style, past.color), (CoverStyle.mosaic, CoverColor.orange));
  });

  test('open sets show the logged weight where all were planned the same', () {
    final exercise = exerciseWith([
      (goalReps: 8, goalWeight: 60, reps: 8, weight: 65, done: true),
      goal(8, 60),
    ], workoutId: 'w');

    final running = runningWorkoutOf(
      completedWorkout(DateTime(2026), id: 'w', exercises: [exercise]),
      currentExerciseId: null,
      lastLoggedAt: null,
      last: const {},
      defaultRestSeconds: 60,
    );

    final sets = running.exercises.single.sets;
    expect([for (final set in sets) set.planned.kg], [60, 65]);
    expect(running.exercises.single.takesOverWeight, isTrue);
  });

  test('last time is the set of the same kind and number', () {
    WorkoutExercise bench(String id, List<(String, double)> sets) {
      final exercise = exerciseWith([
        for (final (_, kg) in sets) done(8, kg),
      ], workoutId: id);
      return exercise.copyWith(
        sets: [
          for (final (i, set) in exercise.sets.indexed)
            set.copyWith(kind: SetKind.read(sets[i].$1)),
        ],
      );
    }

    final running = runningWorkoutOf(
      completedWorkout(
        DateTime(2026),
        id: 'w',
        exercises: [
          bench('w', [('normal', 80), ('warmUp', 40), ('windDown', 50)]),
        ],
      ),
      currentExerciseId: null,
      lastLoggedAt: null,
      last: const {
        'bench-press': [
          SetEntry.strength(reps: 8, kg: 30, kind: SetKind.warmUp),
          SetEntry.strength(reps: 8, kg: 75),
        ],
      },
      defaultRestSeconds: 60,
    );

    final sets = running.exercises.single.sets;
    expect(
      [for (final set in sets) set.kind],
      [SetKind.normal, SetKind.warmUp, SetKind.windDown],
    );
    expect([for (final set in sets) set.last?.kg], [75, 30, null]);
  });

  test('a set from last time starts with it and keeps its goal', () {
    const planned = PlannedExercise(
      id: 'p',
      exercise: ExerciseInfo(
        id: 'bench-press',
        name: 'Bench press',
        kind: ExerciseKind.strength,
        equipment: Equipment.barbell,
      ),
      sets: [SetEntry.strength(reps: 8, kg: 60)],
      restSeconds: 90,
      way: WeightWay.climbs,
      topReps: 12,
    );
    final template = templateOfPlan(
      const WorkoutPlan(
        id: 'plan',
        name: 'Push',
        style: CoverStyle.bloom,
        color: CoverColor.night,
        exercises: [planned],
      ),
      prefill: (planned) => prefillsOf(
        planned.sets,
        exercise: planned.exercise,
        way: planned.way,
        topReps: planned.topReps,
        last: const [SetEntry.strength(reps: 10, kg: 80)],
        unit: WeightUnit.kg,
      ),
    );
    final running = runningWorkoutOf(
      template.copyWith(startedAt: DateTime(2026)),
      currentExerciseId: null,
      lastLoggedAt: null,
      last: const {},
      defaultRestSeconds: 60,
    ).exercises.single;

    final set = running.sets.single;
    expect((set.planned.reps, set.planned.kg), (10, 80.0));
    expect((set.goalReps, set.isPrefilled, running.topReps), (8, true, 12));
  });

  test('without a last time nothing is taken over', () {
    final starts = prefillsOf(
      const [SetEntry.strength(reps: 8, kg: 60)],
      exercise: const ExerciseInfo(
        id: 'bench-press',
        name: 'Bench press',
        kind: ExerciseKind.strength,
        equipment: Equipment.barbell,
      ),
      way: WeightWay.last,
      topReps: null,
      last: const [],
      unit: WeightUnit.kg,
    );

    expect(starts, [null]);
  });

  test('a set changed ahead starts with that and names it as goal', () {
    final workout = Workout(
      id: 'w',
      name: 'Push day',
      startedAt: DateTime(2026, 6, 1),
      exercises: [
        WorkoutExercise(
          workoutId: 'w',
          exerciseSlug: 'bench-press',
          sets: [
            WorkoutSet(
              workoutExerciseId: 'e',
              setIndex: 0,
              targetReps: 8,
              targetWeight: 60,
              changedReps: 5,
              changedWeight: 0,
            ),
          ],
        ),
      ],
    );

    final set = runningWorkoutOf(
      workout,
      currentExerciseId: null,
      lastLoggedAt: null,
      last: const {},
      defaultRestSeconds: 90,
    ).exercises.single.sets.single;

    expect((set.planned.kg, set.planned.reps, set.goalReps), (0, 5, 5));
    expect(
      (set.hasOwnWeight, set.hasOwnReps, set.isPrefilled),
      (true, true, true),
    );
  });
}
