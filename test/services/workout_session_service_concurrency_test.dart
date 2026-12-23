import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/models/workout.dart';
import 'package:zenith/models/workout_exercise.dart';
import 'package:zenith/models/workout_set.dart';
import 'package:zenith/services/workout_service.dart';
import 'package:zenith/services/workout_session_service.dart';

import '../helpers/test_database.dart';

/// Overlapping edits against a real database: the in-memory session and the
/// stored rows must both keep every change.
void main() {
  useTestDatabase();

  final service = WorkoutSessionService.instance;

  setUp(() async {
    service.notificationService = FakeNotifications();
    await service.startWorkout(_template);
  });

  tearDown(() => service.clearActiveSession());

  WorkoutExercise exercise([int index = 0]) =>
      service.currentSession!.exercises[index];

  Future<Workout> storedSession() async {
    await service.loadActiveSession();
    return service.currentSession!;
  }

  List<(int?, double?)> values(WorkoutExercise exercise) => [
    for (final set in exercise.sets) (set.actualReps, set.actualWeight),
  ];

  test('starting a workout does not reload the history', () async {
    var reloads = 0;
    void count() => reloads++;
    WorkoutService.instance.addListener(count);
    addTearDown(() => WorkoutService.instance.removeListener(count));

    await service.startWorkout(_template);

    expect(reloads, 0);
  });

  Future<void> log(int reps, double weight) => service.logSet(exercise().id, (
    reps: reps,
    weight: weight,
    durationSeconds: null,
    difficulty: null,
  ));

  test('two overlapping logged sets are both kept', () async {
    await service.addSet(exercise().id);

    await Future.wait([log(8, 70), log(6, 75)]);

    expect(values(exercise()), [(8, 70.0), (6, 75.0)]);
    expect(values((await storedSession()).exercises.first), [
      (8, 70.0),
      (6, 75.0),
    ]);
  });

  test('a set logged during an add-set is kept', () async {
    await Future.wait([service.addSet(exercise().id), log(8, 70)]);

    expect(exercise().sets.map((set) => set.actualReps), [8, null]);
    final stored = (await storedSession()).exercises.first;
    expect(stored.sets.map((set) => set.actualReps), [8, null]);
  });

  test('a new set repeats the values logged in the previous one', () async {
    await Future.wait([log(8, 70), service.addSet(exercise(1).id)]);
    await service.addSet(exercise().id);

    expect(values(exercise()), [(8, 70.0), (8, 70.0)]);
  });

  test('removing an exercise keeps a set logged at the same time', () async {
    await Future.wait([log(8, 70), service.removeExercise(exercise(1).id)]);

    expect(exercise().sets.map((set) => set.actualReps), [8]);
    final stored = await storedSession();
    expect(stored.exercises.single.sets.single.actualReps, 8);
  });

  test('advancing after every exercise was removed does nothing', () async {
    await service.removeExercise(exercise(1).id);
    await service.removeExercise(exercise().id);

    await service.nextSet();

    expect(service.currentSession!.exercises, isEmpty);
  });

  test('adding an exercise keeps a set logged at the same time', () async {
    await Future.wait([
      log(8, 70),
      service.addPlannedExercise('plank', [
        (
          reps: 10,
          weight: 0,
          restSeconds: 60,
          durationSeconds: null,
          difficulty: null,
        ),
      ]),
    ]);

    final stored = await storedSession();
    expect(stored.exercises, hasLength(3));
    expect(stored.exercises.first.sets.first.actualReps, 8);
    expect(stored.exercises.last.sets.first.targetReps, 10);
  });
}

final _template = Workout(
  id: 'template',
  name: 'Push',
  exercises: [
    for (final slug in ['bench-press', 'push-up'])
      WorkoutExercise(
        id: 'template-$slug',
        workoutId: 'template',
        exerciseSlug: slug,
        sets: [
          WorkoutSet(
            workoutExerciseId: 'template-$slug',
            setIndex: 0,
            targetReps: 10,
            targetWeight: 60,
          ),
        ],
      ),
  ],
);
