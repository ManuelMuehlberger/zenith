import 'package:zenith/domain/weight_way.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/models/workout_exercise.dart';
import 'package:zenith/models/workout_set.dart';
import 'package:zenith/domain/set_kind.dart';

void main() {
  group('WorkoutExercise', () {
    late WorkoutExercise workoutExercise;

    setUp(() {
      workoutExercise = WorkoutExercise(
        workoutId: 'workout1',
        exerciseSlug: 'bench-press',
        notes: 'Test notes',
        orderIndex: 1,
      );
    });

    test('should create a workout exercise with default values', () {
      expect(workoutExercise.id, isNotNull);
      expect(workoutExercise.workoutId, 'workout1');
      expect(workoutExercise.exerciseSlug, 'bench-press');
      expect(workoutExercise.notes, 'Test notes');
      expect(workoutExercise.orderIndex, 1);
      expect(workoutExercise.sets, isEmpty);
      expect(workoutExercise.exerciseDetail, isNull);
    });

    test('should create a workout exercise from map', () {
      final map = {
        'id': 'exercise1',
        'workoutId': 'workout1',
        'exerciseSlug': 'squat',
        'notes': 'Leg day',
        'orderIndex': 2,
      };

      final exerciseFromMap = WorkoutExercise.fromMap(map);

      expect(exerciseFromMap.id, 'exercise1');
      expect(exerciseFromMap.workoutId, 'workout1');
      expect(exerciseFromMap.exerciseSlug, 'squat');
      expect(exerciseFromMap.notes, 'Leg day');
      expect(exerciseFromMap.orderIndex, 2);
      expect(exerciseFromMap.sets, isEmpty);
      expect(exerciseFromMap.exerciseDetail, isNull);
    });

    test('should convert workout exercise to map', () {
      final map = workoutExercise.toMap();

      expect(map['id'], workoutExercise.id);
      expect(map['workoutId'], 'workout1');
      expect(map['exerciseSlug'], 'bench-press');
      expect(map['notes'], 'Test notes');
      expect(map['orderIndex'], 1);
    });

    test('should copy with new values', () {
      final copiedExercise = workoutExercise.copyWith(
        notes: 'Updated notes',
        orderIndex: 3,
      );

      expect(copiedExercise.id, workoutExercise.id);
      expect(copiedExercise.workoutId, workoutExercise.workoutId);
      expect(copiedExercise.exerciseSlug, workoutExercise.exerciseSlug);
      expect(copiedExercise.notes, 'Updated notes');
      expect(copiedExercise.orderIndex, 3);
      expect(copiedExercise.sets, workoutExercise.sets);
    });

    test('should copy with null values', () {
      final exerciseWithNotes = workoutExercise.copyWith(notes: 'Some notes');
      final copiedExercise = exerciseWithNotes.copyWith(notes: null);

      expect(copiedExercise.notes, isNull);
    });

    test('should keep sets immutable and allow clearing nullable fields', () {
      final exerciseWithSet = workoutExercise.copyWith(
        sets: [WorkoutSet(workoutExerciseId: workoutExercise.id, setIndex: 0)],
      );
      final copiedExercise = exerciseWithSet.copyWith(
        orderIndex: null,
        exerciseDetail: null,
      );

      expect(copiedExercise.orderIndex, isNull);
      expect(copiedExercise.exerciseDetail, isNull);
      expect(
        () => copiedExercise.sets.add(
          WorkoutSet(workoutExerciseId: copiedExercise.id, setIndex: 1),
        ),
        throwsUnsupportedError,
      );
    });

    test('should calculate total sets', () {
      final exerciseWithSets = workoutExercise.copyWith(
        sets: List.generate(
          3,
          (index) => WorkoutSet(
            workoutExerciseId: workoutExercise.id,
            setIndex: index,
          ),
        ),
      );

      expect(exerciseWithSets.totalSets, 3);
    });
  });

  group('planned weight', () {
    WorkoutExercise exercise(List<(double, double?)> sets) => WorkoutExercise(
      workoutId: 'w',
      exerciseSlug: 'squat',
      sets: [
        for (final (index, (target, actual)) in sets.indexed)
          WorkoutSet(
            workoutExerciseId: 'e',
            setIndex: index,
            targetWeight: target,
            actualWeight: actual,
            isCompleted: actual != null,
          ),
      ],
    );

    List<double?> planned(WorkoutExercise exercise) => [
      for (var i = 0; i < exercise.sets.length; i++)
        exercise.plannedWeightOf(i),
    ];

    test('the same for all takes over the last logged one', () {
      final same = exercise([(60, 62.5), (60, 65), (60, null), (60, null)]);

      expect(same.isPlannedUniform, isTrue);
      expect(planned(same), [60, 60, 65, 65]);
    });

    test('different ones are kept', () {
      final ramp = exercise([(60, 62.5), (70, null), (80, null)]);

      expect(ramp.isPlannedUniform, isFalse);
      expect(planned(ramp), [60, 70, 80]);
    });
  });

  test('only normal sets pass a weight on or take one', () {
    final sets = [
      for (final (i, kind) in [
        SetKind.warmUp,
        SetKind.normal,
        SetKind.normal,
      ].indexed)
        WorkoutSet(
          workoutExerciseId: 'e',
          setIndex: i,
          targetReps: 8,
          targetWeight: kind == SetKind.warmUp ? 20.0 : 60.0,
          kind: kind,
        ),
    ];
    final exercise = WorkoutExercise(
      workoutId: 'w',
      exerciseSlug: 'bench-press',
      sets: [
        sets[0].copyWith(actualReps: 8, actualWeight: 25.0, isCompleted: true),
        ...sets.skip(1),
      ],
    );

    expect(exercise.isPlannedUniform, isTrue);
    expect(exercise.plannedWeightOf(1), 60);
  });

  test('the way and the range of the plan are stored', () {
    final exercise = WorkoutExercise(
      workoutId: 'w',
      exerciseSlug: 'bench-press',
      weightWay: WeightWay.climbs,
      topReps: 12,
    );

    final read = WorkoutExercise.fromMap(exercise.toMap());

    expect((read.weightWay, read.topReps), (WeightWay.climbs, 12));
    expect(read.copyWith(notes: 'x').weightWay, WeightWay.climbs);
    expect(
      WorkoutExercise.fromMap({
        ...exercise.toMap(),
        'weightWay': null,
      }).weightWay,
      WeightWay.last,
    );
  });

  test('sets that start with one weight are uniform', () {
    WorkoutSet set(int index, {required double start}) => WorkoutSet(
      workoutExerciseId: 'e',
      setIndex: index,
      targetReps: 8,
      targetWeight: 60,
      startWeight: start,
    );
    WorkoutExercise of(List<WorkoutSet> sets) => WorkoutExercise(
      workoutId: 'w',
      exerciseSlug: 'bench-press',
      sets: sets,
    );

    final even = of([set(0, start: 70), set(1, start: 70)]);
    final ramp = of([set(0, start: 70), set(1, start: 72.5)]);

    expect((even.isPlannedUniform, even.plannedWeightOf(1)), (true, 70.0));
    expect(ramp.isPlannedUniform, isFalse);
  });

  test('a weight changed ahead holds, the others take over as before', () {
    WorkoutSet set(int index, {bool done = false, double? changed}) =>
        WorkoutSet(
          workoutExerciseId: 'e',
          setIndex: index,
          targetWeight: 60,
          actualWeight: done ? 70 : null,
          changedWeight: changed,
          isCompleted: done,
        );
    final exercise = WorkoutExercise(
      workoutTemplateId: 't',
      exerciseSlug: 'bench-press',
      sets: [set(0, done: true), set(1, changed: 50), set(2)],
    );

    expect(exercise.plannedWeightOf(1), 50);
    expect(exercise.plannedWeightOf(2), 70);
  });
}
