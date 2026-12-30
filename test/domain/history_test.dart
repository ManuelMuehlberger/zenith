import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/history.dart';
import 'package:zenith/domain/plan.dart';

void main() {
  test('rest and planned sets of a past exercise can be unknown', () {
    const exercise = PastExercise(
      id: 'e',
      exercise: ExerciseInfo(
        id: 'bench',
        name: 'Bench press',
        kind: ExerciseKind.strength,
        equipment: Equipment.barbell,
      ),
      sets: [],
    );

    expect((exercise.restSeconds, exercise.plannedSets), (null, null));
  });

  test('a past workout adds up its sets and weight', () {
    final exercise = PastExercise(
      id: 'e',
      exercise: ExerciseInfo(
        id: 'bench',
        name: 'Bench press',
        kind: ExerciseKind.strength,
        equipment: Equipment.barbell,
      ),
      sets: [
        SetEntry.strength(reps: 8, kg: 60),
        SetEntry.strength(reps: 6, kg: 62.5),
      ],
    );
    final workout = PastWorkout(
      id: 'w',
      name: 'Push day',
      style: CoverStyle.mosaic,
      color: CoverColor.orange,
      startedAt: DateTime(2026, 12, 16),
      minutes: 52,
      exercises: [exercise, exercise],
    );

    expect(workout.setCount, 4);
    expect(workout.totalKg, 1710);
  });

  test('a warm-up is no set and lifts nothing, a wind-down does both', () {
    final workout = PastWorkout(
      id: 'w',
      name: 'Push day',
      style: CoverStyle.mosaic,
      color: CoverColor.orange,
      startedAt: DateTime(2026, 12, 16),
      minutes: 52,
      exercises: [
        PastExercise(
          id: 'e',
          exercise: ExerciseInfo(
            id: 'bench',
            name: 'Bench press',
            kind: ExerciseKind.strength,
            equipment: Equipment.barbell,
          ),
          sets: [
            for (final kind in SetKind.values)
              SetEntry.strength(reps: 10, kg: 10, kind: kind),
          ],
        ),
      ],
    );

    expect((workout.setCount, workout.totalKg), (2, 200));
  });

  test('help on an assisted machine is not lifted', () {
    PastExercise done(String id, double kg) => PastExercise(
      id: id,
      exercise: ExerciseInfo(
        id: id,
        name: id,
        kind: ExerciseKind.strength,
        equipment: Equipment.machine,
      ),
      sets: [SetEntry.strength(reps: 10, kg: kg)],
    );
    final workout = PastWorkout(
      id: 'w',
      name: 'Pull day',
      style: CoverStyle.mosaic,
      color: CoverColor.orange,
      startedAt: DateTime(2026, 12, 16),
      minutes: 30,
      exercises: [
        done('assisted-pull-up', 20),
        done('assisted-chin-up', 20),
        done('assisted-dip', 20),
        done('pulldown', 50),
      ],
    );

    expect((workout.setCount, workout.totalKg), (4, 500));
  });
}
