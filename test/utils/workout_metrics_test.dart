import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/models/workout_exercise.dart';
import 'package:zenith/models/workout_set.dart';
import 'package:zenith/utils/workout_metrics.dart';

import '../helpers/test_database.dart';

void main() {
  int minutes(List<WorkoutExercise> exercises) =>
      WorkoutMetrics.estimateWorkoutDuration(exercises);

  test('many reps and heavy weights take longer', () {
    final light = minutes([
      exerciseWith([goal(5, 60)]),
    ]);

    expect(
      minutes([
        exerciseWith([goal(10, 60)]),
      ]),
      light + 1,
    );
    expect(
      minutes([
        exerciseWith([goal(10, 61)]),
      ]),
      light + 2,
    );
    expect(minutes([]), 0);
  });

  test('a cardio set takes its target duration', () {
    WorkoutExercise cardio(int seconds) => exerciseWith([]).copyWith(
      sets: [
        WorkoutSet(
          workoutExerciseId: 'a',
          setIndex: 0,
          targetDurationSeconds: seconds,
        ),
      ],
    );

    expect(minutes([cardio(1800)]) - minutes([cardio(60)]), 29);
  });
}
