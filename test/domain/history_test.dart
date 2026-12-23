import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/history.dart';
import 'package:zenith/domain/plan.dart';

void main() {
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
}
