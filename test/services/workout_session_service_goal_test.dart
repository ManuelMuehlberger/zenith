import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/models/workout.dart';
import 'package:zenith/models/workout_exercise.dart';
import 'package:zenith/models/workout_set.dart';
import 'package:zenith/services/workout_session_service.dart';

import '../helpers/test_database.dart';

/// The next-set action of the notification records the goal of a set for any value that was left empty.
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

  /// Puts [values] into the first set of the running workout.
  void enter(WorkoutSet Function(WorkoutSet set) values) {
    final session = service.currentSession!;
    final first = session.exercises.first;
    service.currentSession = session.copyWith(
      exercises: [
        first.copyWith(sets: [values(first.sets.first)]),
        ...session.exercises.skip(1),
      ],
    );
  }

  test('advancing past an untouched set records its goal', () async {
    await service.nextSet();

    expect((set_().actualReps, set_().actualWeight), (10, 60.0));
    expect(service.currentSession!.totalWeight, 600);
    await service.loadActiveSession();
    expect(service.currentSession!.totalWeight, 600);
  });

  test('values that are there are kept, including a 0', () async {
    enter((set) => set.copyWith(actualReps: 8, actualWeight: 0.0));

    await service.nextSet();

    expect((set_().actualReps, set_().actualWeight), (8, 0.0));
  });

  test('a missing value takes the goal', () async {
    enter((set) => set.copyWith(actualReps: 8));

    await service.nextSet();

    expect((set_().actualReps, set_().actualWeight), (8, 60.0));
  });

  test('a cardio set records duration and difficulty', () async {
    await service.nextSet();
    await service.nextSet();

    expect((set_(1).actualDurationSeconds, set_(1).actualDifficulty), (900, 6));
    expect((set_(1).actualReps, set_(1).actualWeight), (null, null));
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
