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

  test('a set is a normal one unless it says otherwise', () {
    const set = SetEntry.strength(reps: 8, kg: 40);

    expect(set.kind, SetKind.normal);
    expect(set.copyWith(kind: SetKind.warmUp).kind, SetKind.warmUp);
    expect(set.copyWith(kg: 50).kg, 50);
    expect(const SetEntry.cardio(seconds: 60, level: 1).kind, SetKind.normal);
  });

  test(
    'a planned exercise goes by last time, a range only where it climbs',
    () {
      const planned = PlannedExercise(
        id: 'e',
        exercise: ExerciseInfo(
          id: 'bench',
          name: 'Bench press',
          kind: ExerciseKind.strength,
          equipment: Equipment.barbell,
        ),
        sets: [SetEntry.strength(reps: 8, kg: 60)],
        restSeconds: 90,
      );

      expect((planned.way, planned.range), (WeightWay.last, null));
      final climbs = planned.copyWith(way: WeightWay.climbs, topReps: 12);
      expect(climbs.range, 12);
      expect(climbs.copyWith(way: WeightWay.fixed).range, isNull);
      expect(climbs.copyWith(restSeconds: 60).topReps, 12);
    },
  );
}
