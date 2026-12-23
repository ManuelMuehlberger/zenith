import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/models/workout.dart';
import 'package:zenith/models/workout_exercise.dart';
import 'package:zenith/models/workout_set.dart';
import 'package:zenith/services/workout_session_service.dart';

import '../helpers/test_database.dart';

/// Ticking a set records its goal for any value that was left empty.
void main() {
  useTestDatabase();

  final service = WorkoutSessionService.instance;

  setUp(() async {
    service.notificationService = FakeNotifications();
    await service.startWorkout(_template);
  });

  tearDown(() => service.clearActiveSession());

  WorkoutSet set_([int exercise = 0]) =>
      service.currentSession!.exercises[exercise].sets.first;

  Future<void> tick([int exercise = 0]) => service.toggleSetCompletion(
    service.currentSession!.exercises[exercise].id,
    set_(exercise).id,
  );

  Future<void> update({
    int exercise = 0,
    int? reps,
    double? weight,
    Set<SetValue> cleared = const {},
  }) => service.updateSet(
    service.currentSession!.exercises[exercise].id,
    set_(exercise).id,
    actualReps: reps,
    actualWeight: weight,
    cleared: cleared,
  );

  test('ticking an untouched set records its goal', () async {
    await tick();

    expect((set_().actualReps, set_().actualWeight), (10, 60.0));
    expect(service.currentSession!.totalWeight, 600);
    await service.loadActiveSession();
    expect(service.currentSession!.totalWeight, 600);
  });

  test('typed values are kept, including a typed 0', () async {
    await update(reps: 8, weight: 0);

    await tick();

    expect((set_().actualReps, set_().actualWeight), (8, 0.0));
  });

  test('an emptied field takes the goal', () async {
    await update(reps: 8, weight: 70);
    await update(cleared: {SetValue.weight});
    expect((set_().actualReps, set_().actualWeight), (8, null));

    await tick();

    expect((set_().actualReps, set_().actualWeight), (8, 60.0));
  });

  test('unticking keeps the values', () async {
    await tick();
    await tick();

    expect(set_().isCompleted, isFalse);
    expect((set_().actualReps, set_().actualWeight), (10, 60.0));
  });

  test('ticking a cardio set records duration and difficulty', () async {
    await tick(1);

    expect((set_(1).actualDurationSeconds, set_(1).actualDifficulty), (900, 6));
    expect((set_(1).actualReps, set_(1).actualWeight), (null, null));
  });

  test('the notification next-set action records the goal too', () async {
    await service.nextSet();

    expect((set_().actualReps, set_().actualWeight), (10, 60.0));
  });
}

final _template = Workout(
  id: 'template',
  name: 'Mixed',
  exercises: [
    WorkoutExercise(
      id: 'strength',
      workoutId: 'template',
      exerciseSlug: 'bench-press',
      sets: [
        WorkoutSet(
          workoutExerciseId: 'strength',
          setIndex: 0,
          targetReps: 10,
          targetWeight: 60,
        ),
      ],
    ),
    WorkoutExercise(
      id: 'cardio',
      workoutId: 'template',
      exerciseSlug: 'rowing',
      sets: [
        WorkoutSet(
          workoutExerciseId: 'cardio',
          setIndex: 0,
          targetDurationSeconds: 900,
          targetDifficulty: 6,
        ),
      ],
    ),
  ],
);
