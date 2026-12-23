import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/models/exercise.dart';
import 'package:zenith/models/muscle_group.dart';
import 'package:zenith/models/workout.dart';
import 'package:zenith/services/exercise_service.dart';
import 'package:zenith/services/insights/workout_filter.dart';

import '../../helpers/test_database.dart';

void main() {
  final now = DateTime(2026, 6, 10, 12);

  Exercise exercise(
    String slug,
    MuscleGroup muscle,
    String equipment, {
    bool bodyWeight = false,
    bool archived = false,
  }) => Exercise(
    slug: slug,
    name: slug,
    primaryMuscleGroup: muscle,
    secondaryMuscleGroups: const [],
    instructions: const [],
    image: '',
    animation: '',
    equipment: equipment,
    isBodyWeightExercise: bodyWeight,
    isArchived: archived,
  );

  setUp(() {
    ExerciseService.instance.setDependenciesForTesting(
      seedExercises: [
        exercise('bench-press', MuscleGroup.chest, 'Barbell'),
        exercise('push-up', MuscleGroup.chest, 'None', bodyWeight: true),
        exercise('squat', MuscleGroup.quads, 'Barbell'),
      ],
    );
  });
  tearDown(ExerciseService.instance.resetForTesting);

  final push = completedWorkout(
    DateTime(2026, 6, 1),
    name: 'Push',
    exercises: [
      exerciseWith([done(10, 60), unticked(10, 200)]),
      exerciseWith([done(20, 0)], slug: 'push-up'),
    ],
  );
  final legs = completedWorkout(
    DateTime(2026, 6, 2),
    name: 'Legs',
    exercises: [
      exerciseWith([done(5, 100)], slug: 'squat'),
    ],
  );

  List<String> names(Map<String, dynamic> filters, [List<Workout>? workouts]) =>
      [
        for (final workout in WorkoutFilter(
          filters,
        ).apply(workouts ?? [push, legs], now))
          workout.name,
      ];

  test('each filter selects the workouts it matches', () {
    expect(names({}), ['Push', 'Legs']);
    expect(names({'workoutName': 'Legs'}), ['Legs']);
    expect(names({'muscleGroup': 'Chest'}), ['Push']);
    expect(names({'equipment': 'Barbell'}), ['Push', 'Legs']);
    expect(names({'isBodyWeight': true}), ['Push']);
    expect(names({'muscleGroup': 'Quads', 'isBodyWeight': true}), isEmpty);
  });

  test('filters still know exercises that were deleted', () {
    ExerciseService.instance.setDependenciesForTesting(
      seedExercises: [
        exercise('squat', MuscleGroup.quads, 'Barbell', archived: true),
      ],
    );

    expect(names({'muscleGroup': 'Quads'}), ['Legs']);
  });

  test('running, undated and future workouts do not count', () {
    expect(
      names({}, [
        Workout(
          name: 'Running',
          status: WorkoutStatus.inProgress,
          startedAt: now,
        ),
        Workout(name: 'Undated', status: WorkoutStatus.completed),
        completedWorkout(now.add(const Duration(days: 1)), name: 'Future'),
      ]),
      isEmpty,
    );
  });

  test('totals contain only completed sets of matching exercises', () {
    final all = WorkoutFilter({});
    expect((all.volumeOf(push), all.setCountOf(push)), (600, 2));

    final bodyWeight = WorkoutFilter({'isBodyWeight': true});
    expect((bodyWeight.volumeOf(push), bodyWeight.setCountOf(push)), (0, 1));
  });

  test('a duration is never negative or unknown', () {
    expect(push.durationMinutes, 60);
    expect(push.copyWith(completedAt: null).durationMinutes, 0);
    expect(push.copyWith(completedAt: DateTime(2026, 5, 1)).durationMinutes, 0);
  });
}
