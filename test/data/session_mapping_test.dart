import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/data/session_mapping.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/models/workout.dart';
import 'package:zenith/models/workout_exercise.dart';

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
}
