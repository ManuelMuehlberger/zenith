import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/data/session_mapping.dart';
import 'package:zenith/dev/debug_history.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/history.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/domain/usual_sets.dart';

import '../helpers/bundled_slugs.dart';

ExerciseInfo _info(String id) => ExerciseInfo(
  id: id,
  name: id,
  kind: ExerciseKind.strength,
  equipment: Equipment.values[id.length % Equipment.values.length],
  main: Muscle.values[id.codeUnitAt(0) % Muscle.values.length],
);

void main() {
  test('is quick with two years of history', () {
    final today = DateTime(2026, 12, 27, 18);
    final made = buildDebugHistory(today: today, known: bundledSlugs());
    final history = [
      for (final workout in made.workouts.reversed)
        pastWorkoutOf(workout, minutes: 45),
    ].map((workout) => _described(workout)).toList();
    expect(history.length, greaterThan(280));
    final often = history.first.exercises.first.exercise;

    final watch = Stopwatch()..start();
    for (var i = 0; i < 100; i++) {
      // Done often, then never, which looks at the most.
      for (final exercise in [often, _info('never-done')]) {
        usualSets(exercise, history: history, today: today, usualRest: 120);
      }
    }
    final each = watch.elapsedMicroseconds / 200 / 1000;

    // Far below one frame, also on a phone several times slower.
    expect(each, lessThan(8), reason: '$each ms each');
  });
}

PastWorkout _described(PastWorkout workout) => PastWorkout(
  id: workout.id,
  planId: workout.planId,
  name: workout.name,
  style: workout.style,
  color: workout.color,
  startedAt: workout.startedAt,
  minutes: workout.minutes,
  exercises: [
    for (final done in workout.exercises)
      PastExercise(
        id: done.id,
        exercise: _info(done.exercise.id),
        sets: done.sets,
        restSeconds: done.restSeconds,
        plannedSets: done.plannedSets,
      ),
  ],
);
