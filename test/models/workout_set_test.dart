import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/models/workout_set.dart';
import 'package:zenith/domain/set_kind.dart';

void main() {
  group('WorkoutSet', () {
    test('WorkoutSet.fromMap creates a valid WorkoutSet object', () {
      final map = {
        'id': 'set1',
        'workoutExerciseId': 'w_ex1',
        'setIndex': 0,
        'targetReps': 10,
        'targetWeight': 50.5,
        'targetRestSeconds': 60,
        'targetDurationSeconds': 120,
        'targetDifficulty': 3,
        'actualReps': 8,
        'actualWeight': 50.5,
        'actualDurationSeconds': 130,
        'actualDifficulty': 2,
        'isCompleted': 1,
      };

      final workoutSet = WorkoutSet.fromMap(map);

      expect(workoutSet.id, 'set1');
      expect(workoutSet.workoutExerciseId, 'w_ex1');
      expect(workoutSet.setIndex, 0);
      expect(workoutSet.targetReps, 10);
      expect(workoutSet.targetWeight, 50.5);
      expect(workoutSet.targetRestSeconds, 60);
      expect(workoutSet.targetDurationSeconds, 120);
      expect(workoutSet.targetDifficulty, 3);
      expect(workoutSet.actualReps, 8);
      expect(workoutSet.actualWeight, 50.5);
      expect(workoutSet.actualDurationSeconds, 130);
      expect(workoutSet.actualDifficulty, 2);
      expect(workoutSet.isCompleted, isTrue);
    });

    test('WorkoutSet.toMap creates a valid map', () {
      final workoutSet = WorkoutSet(
        id: 'set1',
        workoutExerciseId: 'w_ex1',
        setIndex: 0,
        targetReps: 10,
        targetWeight: 50.5,
        targetRestSeconds: 60,
        targetDurationSeconds: 120,
        targetDifficulty: 3,
        actualReps: 8,
        actualWeight: 50.5,
        actualDurationSeconds: 130,
        actualDifficulty: 2,
        isCompleted: true,
      );

      final map = workoutSet.toMap();

      expect(map['id'], 'set1');
      expect(map['workoutExerciseId'], 'w_ex1');
      expect(map['setIndex'], 0);
      expect(map['targetReps'], 10);
      expect(map['targetWeight'], 50.5);
      expect(map['targetRestSeconds'], 60);
      expect(map['targetDurationSeconds'], 120);
      expect(map['targetDifficulty'], 3);
      expect(map['actualReps'], 8);
      expect(map['actualWeight'], 50.5);
      expect(map['actualDurationSeconds'], 130);
      expect(map['actualDifficulty'], 2);
      expect(map['isCompleted'], 1);
    });

    test('copyWith creates a copy with updated values', () {
      final workoutSet = WorkoutSet(
        workoutExerciseId: 'w_ex1',
        setIndex: 0,
        targetReps: 10,
        targetDurationSeconds: 120,
        isCompleted: false,
      );

      final updatedSet = workoutSet.copyWith(
        actualReps: 10,
        actualWeight: 55.0,
        actualDurationSeconds: 130,
        actualDifficulty: 2,
        isCompleted: true,
      );

      expect(updatedSet.id, workoutSet.id);
      expect(updatedSet.targetReps, 10);
      expect(updatedSet.targetDurationSeconds, 120);
      expect(updatedSet.actualReps, 10);
      expect(updatedSet.actualWeight, 55.0);
      expect(updatedSet.actualDurationSeconds, 130);
      expect(updatedSet.actualDifficulty, 2);
      expect(updatedSet.isCompleted, isTrue);
      expect(workoutSet.isCompleted, isFalse);
    });

    test('copyWith handles nulling out values', () {
      final workoutSet = WorkoutSet(
        workoutExerciseId: 'w_ex1',
        setIndex: 0,
        actualReps: 10,
        actualWeight: 50.0,
      );

      final updatedSet = workoutSet.copyWith(
        actualReps: null,
        actualWeight: null,
      );

      expect(updatedSet.actualReps, isNull);
      expect(updatedSet.actualWeight, isNull);
    });

    test('copyWith creates a new immutable value object', () {
      final workoutSet = WorkoutSet(
        workoutExerciseId: 'w_ex1',
        setIndex: 0,
        targetReps: 8,
        targetWeight: 42.5,
      );

      final updatedSet = workoutSet.copyWith(
        targetReps: 12,
        targetWeight: 45.0,
        isCompleted: true,
      );

      expect(workoutSet.targetReps, 8);
      expect(workoutSet.targetWeight, 42.5);
      expect(workoutSet.isCompleted, isFalse);
      expect(updatedSet.targetReps, 12);
      expect(updatedSet.targetWeight, 45.0);
      expect(updatedSet.isCompleted, isTrue);
    });
  });

  test('the kind is stored, anything unknown is a normal set', () {
    final set = WorkoutSet(
      workoutExerciseId: 'e',
      setIndex: 0,
      kind: SetKind.warmUp,
    );

    expect(set.toMap()['kind'], 'warmUp');
    expect(WorkoutSet.fromMap(set.toMap()).kind, SetKind.warmUp);
    expect(set.copyWith(setIndex: 1).kind, SetKind.warmUp);
    expect(
      WorkoutSet.fromMap({...set.toMap(), 'kind': null}).kind,
      SetKind.normal,
    );
    expect(
      WorkoutSet.fromMap({...set.toMap(), 'kind': 'drop'}).kind,
      SetKind.normal,
    );
  });

  test('what a set starts with is stored apart from its goal', () {
    final set = WorkoutSet(
      workoutExerciseId: 'e',
      setIndex: 0,
      targetReps: 8,
      targetWeight: 60,
    );
    expect((set.reps, set.weight), (8, 60.0));

    final started = WorkoutSet.fromMap(
      set.copyWith(startReps: 11, startWeight: 62.5).toMap(),
    );

    expect((started.reps, started.weight), (11, 62.5));
    expect((started.targetReps, started.targetWeight), (8, 60.0));
    expect(started.copyWith(startWeight: null).weight, 60);
  });

  test('keeps what was changed ahead', () {
    final set = WorkoutSet(
      workoutExerciseId: 'e',
      setIndex: 0,
      changedReps: 5,
      changedWeight: 62.5,
    );
    final read = WorkoutSet.fromMap(set.toMap());

    expect((read.changedReps, read.changedWeight), (5, 62.5));
    expect(read.copyWith(setIndex: 1).changedWeight, 62.5);
    expect(read.copyWith(changedWeight: null).changedWeight, isNull);
  });
}
