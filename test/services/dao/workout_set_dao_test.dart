import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/models/workout_set.dart';
import 'package:zenith/services/dao/workout_set_dao.dart';

import '../../helpers/test_database.dart';

void main() {
  useTestDatabase();

  final dao = WorkoutSetDao();

  WorkoutSet set_(String exerciseId, int index) => WorkoutSet(
    workoutExerciseId: exerciseId,
    setIndex: index,
    targetReps: 1,
    targetWeight: 2.5,
    targetRestSeconds: 3,
    targetDurationSeconds: 4,
    targetDifficulty: 5,
    startReps: 2,
    startWeight: 3.5,
    changedReps: 4,
    changedWeight: 4.5,
    actualReps: 6,
    actualWeight: 7.5,
    actualDurationSeconds: 8,
    actualDifficulty: 9,
    isCompleted: true,
  );

  test('stores every column', () async {
    await expectStoresEveryColumn(dao, set_('a', 0));
  });

  test('a cleared value is stored as empty', () async {
    final set = set_('a', 0);
    await dao.insert(set);

    await dao.update(set.copyWith(actualWeight: null));

    final stored = (await dao.getById(set.id))!;
    expect((stored.actualReps, stored.actualWeight), (6, null));
  });

  test('returns the sets of an exercise in order', () async {
    for (final (exercise, index) in [('a', 1), ('b', 0), ('a', 0)]) {
      await dao.insert(set_(exercise, index));
    }

    final one = await dao.getWorkoutSetsByWorkoutExerciseIds(['a']);
    expect(one.map((set) => set.setIndex), [0, 1]);
    expect(
      await dao.getWorkoutSetsByWorkoutExerciseIds(['a', 'b']),
      hasLength(3),
    );
  });

  test('writes what was changed ahead', () {
    final map = WorkoutSetDao().toMap(
      WorkoutSet(
        workoutExerciseId: 'e',
        setIndex: 0,
        changedReps: 5,
        changedWeight: 62.5,
      ),
    );

    expect((map['changedReps'], map['changedWeight']), (5, 62.5));
  });
}
