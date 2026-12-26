import 'package:zenith/domain/exercise.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/data/plan_mapping.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/models/workout_exercise.dart';
import 'package:zenith/models/workout_set.dart';
import 'package:zenith/models/workout_template.dart';

void main() {
  // Sets as older versions stored them, with a different rest after each.
  final old = WorkoutExercise(
    id: 'e',
    workoutTemplateId: 't',
    exerciseSlug: 'squat',
    notes: 'Deep',
    sets: [
      for (final (index, rest) in [60, 180].indexed)
        WorkoutSet(
          id: 's$index',
          workoutExerciseId: 'e',
          setIndex: index,
          targetReps: 5,
          targetRestSeconds: rest,
        ),
    ],
  );
  final stored = (
    template: WorkoutTemplate(id: 't', name: 'Legs'),
    exercises: [old],
  );
  final plan = planOf(stored, infoOf: (_) => null, defaultRestSeconds: 120);

  test('a template reads as a plan', () {
    expect((plan.style, plan.color), (CoverStyle.mosaic, CoverColor.orange));
    expect(plan.exercises.single.restSeconds, 60);
    expect(plan.exercises.single.exercise.name, 'squat');
    expect(plan.exercises.single.sets.map((set) => set.kg), [0, 0]);
  });

  test('an unchanged exercise keeps its stored sets', () {
    final rows = storedPlanOf(plan, stored: stored, defaultRestSeconds: 120);

    final sets = rows.exercises.single.sets;
    expect(sets.map((set) => set.id), ['s0', 's1']);
    expect(sets.map((set) => set.targetRestSeconds), [60, 180]);
    expect(sets.first.targetWeight, isNull);
  });

  test('a changed one is written anew, and a name is never empty', () {
    final changed = WorkoutPlan(
      id: 't',
      name: '  ',
      style: plan.style,
      color: plan.color,
      exercises: [
        PlannedExercise(
          id: 'e',
          exercise: plan.exercises.single.exercise,
          restSeconds: 90,
          sets: const [SetEntry.strength(reps: 8, kg: 100)],
        ),
      ],
    );

    final rows = storedPlanOf(changed, stored: stored, defaultRestSeconds: 120);

    expect(rows.template.name, unnamedWorkout);
    final exercise = rows.exercises.single;
    expect((exercise.id, exercise.notes), ('e', 'Deep'));
    expect(exercise.sets.single.targetWeight, 100);
    expect(exercise.sets.single.targetRestSeconds, 90);
  });

  test('a new plan keeps its own picture', () {
    final bench = ExerciseInfo(
      id: 'bench-press',
      name: 'Bench press',
      kind: ExerciseKind.strength,
      equipment: Equipment.barbell,
    );
    final changed = WorkoutPlan(
      id: 'p',
      name: '',
      style: CoverStyle.bloom,
      color: CoverColor.night,
      coverImage: 'cover_a.jpg',
      folderId: 'f',
      exercises: [
        PlannedExercise(
          id: 'e',
          exercise: bench,
          restSeconds: 45,
          sets: const [SetEntry(reps: 5, kg: 62.5, seconds: 3, level: 2)],
        ),
      ],
    );
    expect(
      storedPlanOf(
        changed,
        stored: null,
        defaultRestSeconds: 120,
      ).template.coverImage,
      'cover_a.jpg',
    );
  });

  test('reads the unsaved changes of an earlier version', () {
    const content =
        '{"id":"p","name":"","style":"bloom","color":"night",'
        '"coverImage":"cover_a.jpg","folderId":"f","exercises":['
        '{"id":"e","exerciseId":"bench-press","restSeconds":45,'
        '"sets":[[5,62.5,3,2]]}]}';

    final read = draftPlanOf(content, infoOf: (_) => null);

    expect((read.coverImage, read.folderId), ('cover_a.jpg', 'f'));
    expect(read.exercises.single.sets.single.kg, 62.5);
    expect(read.exercises.single.exercise.name, 'bench-press');
    expect(() => draftPlanOf('no', infoOf: (_) => null), throwsFormatException);
  });

  test('the way and the range are stored and read back', () {
    final climbs = WorkoutPlan(
      id: plan.id,
      name: plan.name,
      style: plan.style,
      color: plan.color,
      exercises: [
        plan.exercises.single.copyWith(way: WeightWay.climbs, topReps: 12),
      ],
    );

    final rows = storedPlanOf(climbs, stored: stored, defaultRestSeconds: 120);
    final read = planOf(rows, infoOf: (_) => null, defaultRestSeconds: 120);

    expect(rows.exercises.single.weightWay, WeightWay.climbs);
    final exercise = read.exercises.single;
    expect((exercise.way, exercise.topReps), (WeightWay.climbs, 12));
  });
}
