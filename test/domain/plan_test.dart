import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/plan.dart';

void main() {
  test('a set is strength or cardio', () {
    final strength = SetEntry.strength(reps: 8, kg: 60);
    final cardio = SetEntry.cardio(seconds: 600, level: 5);
    final empty = SetEntry();

    expect([strength.seconds, strength.level], [0, 0]);
    expect([cardio.reps, cardio.kg], [0, 0]);
    expect(empty.reps, 0);
  });

  test('plans and folders', () {
    final exercise = PlannedExercise(
      id: 'e',
      exercise: ExerciseInfo(
        id: 'bench',
        name: 'Bench press',
        kind: ExerciseKind.strength,
        equipment: Equipment.barbell,
      ),
      sets: [SetEntry()],
      restSeconds: 120,
    );
    final plan = WorkoutPlan(
      id: 'p',
      name: 'Push day',
      style: CoverStyle.mosaic,
      color: CoverColor.orange,
      exercises: [exercise],
    );
    final folder = PlanFolder(id: 'f', name: 'Travel');

    expect(plan.folderId, isNull);
    expect(plan.lastDone, isNull);
    expect(folder.name, 'Travel');
  });
}
