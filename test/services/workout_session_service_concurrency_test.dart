import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:zenith/models/exercise.dart';
import 'package:zenith/models/muscle_group.dart';
import 'package:zenith/models/workout.dart';
import 'package:zenith/models/workout_exercise.dart';
import 'package:zenith/models/workout_set.dart';
import 'package:zenith/services/database_helper.dart';
import 'package:zenith/services/live_workout_notification_service.dart';
import 'package:zenith/services/workout_service.dart';
import 'package:zenith/services/workout_session_service.dart';

/// Overlapping edits against a real database: the in-memory session and the
/// stored rows must both keep every change.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final service = WorkoutSessionService.instance;
  late Directory documents;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
    service.notificationService = _NoNotifications();
  });

  setUp(() async {
    documents = Directory.systemTemp.createTempSync('zenith_session');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => documents.path,
        );
    await service.startWorkout(_template);
  });

  tearDown(() async {
    await service.clearActiveSession();
    await DatabaseHelper().close();
    documents.deleteSync(recursive: true);
  });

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

  test('two overlapping updateSet calls keep both edits', () async {
    final setId = exercise().sets.first.id;

    await Future.wait([
      service.updateSet(exercise().id, setId, actualReps: 8),
      service.updateSet(exercise().id, setId, actualWeight: 100),
    ]);

    expect(values(exercise()), [(8, 100.0)]);
    expect(values((await storedSession()).exercises.first), [(8, 100.0)]);
  });

  test('an edit made during an add-set is kept', () async {
    final setId = exercise().sets.first.id;

    await Future.wait([
      service.addSet(exercise().id),
      service.updateSet(exercise().id, setId, actualReps: 8),
    ]);

    expect(exercise().sets.map((set) => set.actualReps), [8, 10]);
    final stored = (await storedSession()).exercises.first;
    expect(stored.sets.map((set) => set.actualReps), [8, 10]);
  });

  test('a new set repeats the values entered in the previous one', () async {
    final setId = exercise().sets.first.id;

    await Future.wait([
      service.updateSet(exercise().id, setId, actualReps: 8, actualWeight: 70),
      service.addSet(exercise().id),
    ]);

    expect(values(exercise()), [(8, 70.0), (8, 70.0)]);
  });

  test('removing a set keeps an edit made at the same time', () async {
    await service.addSet(exercise().id);
    final [first, second] = exercise().sets;

    await Future.wait([
      service.updateSet(exercise().id, first.id, actualReps: 8),
      service.removeSet(exercise().id, second.id),
    ]);

    expect(exercise().sets.map((set) => set.actualReps), [8]);
    final stored = (await storedSession()).exercises.first;
    expect(stored.sets.map((set) => set.actualReps), [8]);
  });

  test('removing the last set removes the exercise', () async {
    await service.removeSet(exercise().id, exercise().sets.first.id);

    expect(exercise().exerciseSlug, 'push-up');
    expect((await storedSession()).exercises, hasLength(1));
  });

  test('advancing after every exercise was removed does nothing', () async {
    await service.selectExercise(1);
    await service.removeSet(exercise(1).id, exercise(1).sets.first.id);
    await service.removeSet(exercise().id, exercise().sets.first.id);

    await service.nextSet();

    expect(service.currentSession!.exercises, isEmpty);
  });

  test('reordering keeps an edit made at the same time', () async {
    final setId = exercise().sets.first.id;

    await Future.wait([
      service.updateSet(exercise().id, setId, actualReps: 8),
      service.moveExercise(exercise().id, 1),
    ]);

    expect(exercise().exerciseSlug, 'push-up');
    expect(exercise(1).sets.first.actualReps, 8);
    final stored = await storedSession();
    expect(stored.exercises.map((e) => e.exerciseSlug), [
      'push-up',
      'bench-press',
    ]);
    expect(stored.exercises[1].sets.first.actualReps, 8);
  });

  test('adding an exercise keeps an edit made at the same time', () async {
    final setId = exercise().sets.first.id;

    await Future.wait([
      service.updateSet(exercise().id, setId, actualReps: 8),
      service.addExercises([_plank]),
    ]);

    final stored = await storedSession();
    expect(stored.exercises, hasLength(3));
    expect(stored.exercises.first.sets.first.actualReps, 8);
    expect(stored.exercises.last.sets.first.targetReps, 10);
  });
}

final _plank = Exercise(
  slug: 'plank',
  name: 'Plank',
  primaryMuscleGroup: MuscleGroup.abs,
  secondaryMuscleGroups: const [],
  instructions: const [],
  image: '',
  animation: '',
);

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

class _NoNotifications extends Fake implements NotificationServiceAPI {
  @override
  Future<void> startService(Workout session, int exercise, int set) async {}
  @override
  Future<void> updateNotification(
    Workout session,
    int exercise,
    int set,
  ) async {}
  @override
  Future<void> stopService() async {}
  @override
  Future<void> restartServiceIfNeeded(
    Workout? session,
    int exercise,
    int set,
  ) async {}
}
