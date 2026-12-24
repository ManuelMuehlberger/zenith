import 'package:zenith/services/exercise_service.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/data/session_store.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/session.dart';
import 'package:zenith/services/dao/workout_dao.dart';
import 'package:zenith/services/live_workout_notification_service.dart';
import 'package:zenith/services/workout_service.dart';
import 'package:zenith/services/workout_session_service.dart';

import '../helpers/test_database.dart';

class FakeRestNotifications implements RestNotifications {
  final List<String> calls = [];

  /// When the scheduled notification is due, null if none is.
  DateTime? scheduled;

  /// How often the permission was asked for, and what that does.
  var asked = 0;
  Object? refusal;

  /// Whether the rest was already scheduled when it was asked.
  bool? scheduledFirst;

  @override
  Future<void> askPermission() async {
    asked++;
    scheduledFirst ??= scheduled != null;
    if (refusal case final refusal?) throw refusal;
  }

  @override
  Future<void> scheduleRestOver(
    DateTime endsAt, {
    required bool vibrate,
  }) async {
    scheduled = endsAt;
    calls.add('schedule $vibrate');
  }

  @override
  Future<void> showRestOver({required bool vibrate}) async =>
      calls.add('show $vibrate');

  @override
  Future<void> cancelRestOver() async {
    scheduled = null;
    calls.add('cancel');
  }
}

ExerciseInfo _exercise(
  String id, [
  ExerciseKind kind = ExerciseKind.strength,
]) => ExerciseInfo(id: id, name: id, kind: kind, equipment: Equipment.barbell);

final _bench = _exercise('bench-press');
final _squat = _exercise('squat');
final _deadlift = _exercise('deadlift');
final _bike = _exercise('stationary-bike', ExerciseKind.cardio);

PlannedExercise _planned(
  ExerciseInfo exercise,
  List<SetEntry> sets, {
  int rest = 90,
}) => PlannedExercise(
  id: exercise.id,
  exercise: exercise,
  sets: sets,
  restSeconds: rest,
);

const _ten = SetEntry.strength(reps: 10, kg: 60);
const _eight = SetEntry.strength(reps: 8, kg: 60);
const _ride = SetEntry.cardio(seconds: 600, level: 5);

WorkoutPlan _plan(List<PlannedExercise> exercises) => WorkoutPlan(
  id: 'push',
  name: 'Push day',
  style: CoverStyle.rings,
  color: CoverColor.steel,
  exercises: exercises,
);

final _push = _plan([
  _planned(_bench, [_ten, _eight, _eight]),
  _planned(_squat, [_ten], rest: 120),
]);

void main() {
  useTestDatabase();

  final service = WorkoutSessionService.instance;
  late DateTime now;
  late FakeRestNotifications alerts;
  late RunningSessionStore store;
  late int vibrations;
  late bool foreground;
  late bool vibrationOn;
  late ValueNotifier<bool> restTimer;
  final stores = <RunningSessionStore>[];

  RunningSessionStore newStore({Future<void> Function(double)? saveWeight}) {
    final created = RunningSessionStore(
      now: () => now,
      notifications: alerts,
      vibrate: () async => vibrations++,
      isForeground: () => foreground,
      isVibrationOn: () => vibrationOn,
      defaultRestSeconds: () => 75,
      isRestTimerOn: () => restTimer.value,
      settings: restTimer,
      saveBodyWeight: saveWeight,
    );
    stores.add(created);
    return created;
  }

  setUp(() async {
    service.notificationService = FakeNotifications();
    await WorkoutService.instance.loadData();
    now = DateTime(2026, 6, 1, 18);
    alerts = FakeRestNotifications();
    vibrations = 0;
    foreground = true;
    vibrationOn = true;
    restTimer = ValueNotifier(true);
    store = newStore();
  });

  tearDown(() async {
    for (final each in stores) {
      each.dispose();
    }
    stores.clear();
    await service.clearActiveSession();
    service.clock = DateTime.now;
  });

  void pass(Duration time) => now = now.add(time);

  SessionExercise exercise(int index) => store.current!.exercises[index];

  Future<void> log(int index, [SetEntry entry = _ten]) =>
      store.logSet(exercise(index).id, entry);

  List<double?> loggedKg(int index) => [
    for (final set in exercise(index).sets) set.logged?.kg,
  ];

  List<double> plannedKg(int index) => [
    for (final set in exercise(index).sets) set.planned.kg,
  ];

  Future<void> reopen() async {
    for (final each in stores) {
      each.dispose();
    }
    stores.clear();
    await service.clearActiveSession();
    store = newStore();
    await store.load();
  }

  /// A completed bench press of [kg], a day before now.
  Future<void> benchedBefore(List<double> kg) => WorkoutDao().saveWithExercises(
    completedWorkout(
      now.subtract(const Duration(days: 1)),
      id: 'before',
      exercises: [
        exerciseWith([
          for (final weight in kg) done(5, weight),
          unticked(5, 200),
        ], workoutId: 'before'),
      ],
    ),
  );

  group('starting', () {
    test('keeps sets, rest and cover of the plan', () async {
      await benchedBefore([40, 45]);

      await store.start(_push);

      final workout = store.current!;
      expect((workout.name, workout.planId), ('Push day', 'push'));
      expect(
        (workout.style, workout.color),
        (CoverStyle.rings, CoverColor.steel),
      );
      expect(workout.startedAt, now);
      expect(workout.currentExerciseId, exercise(0).id);
      expect([for (final e in workout.exercises) e.restSeconds], [90, 120]);
      expect(
        [for (final set in exercise(0).sets) set.planned.reps],
        [10, 8, 8],
      );
      expect(
        [for (final set in exercise(0).sets) set.last?.kg],
        [40, 45, null],
      );
    });

    test('is refused while a workout runs, also an untouched one', () async {
      await store.startEmpty();

      await expectLater(store.start(_push), throwsStateError);
      await expectLater(
        service.startFreeWorkout(onlyIfIdle: true),
        throwsStateError,
      );

      expect(store.current!.exercises, isEmpty);
    });

    test('an empty workout has a name and a cover', () async {
      await store.startEmpty();

      expect(store.current!.name, 'Workout');
      expect(store.current!.currentExerciseId, isNull);
      expect(service.currentSession!.coverStyle, isNotNull);
    });

    test('repeats a past workout with its values and rest', () async {
      await store.start(_push);
      await log(0, const SetEntry.strength(reps: 6, kg: 70));
      final past = await store.finish(const FinishDetails(minutes: 30));

      await store.repeat(past);

      expect(store.current!.name, 'Push day');
      expect(store.current!.style, CoverStyle.rings);
      final repeated = exercise(0);
      expect((repeated.restSeconds, repeated.sets.length), (90, 1));
      expect(repeated.sets.single.planned.kg, 70);
      expect(repeated.sets.single.planned.reps, 6);
      expect(repeated.sets.single.logged, isNull);
      expect(repeated.sets.single.last!.kg, 70);
    });
  });

  group('logging', () {
    setUp(() => store.start(_push));

    test('the open sets take over the weight and keep their reps', () async {
      await log(0, const SetEntry.strength(reps: 9, kg: 62.5));

      expect(plannedKg(0), [60, 62.5, 62.5]);
      expect([for (final s in exercise(0).sets) s.planned.reps], [10, 8, 8]);
      expect(store.current!.lastLoggedAt, now);
      // What was planned stays stored.
      expect(await countRows('WorkoutSet', 'targetWeight = 62.5'), 0);
    });

    test('twice quickly logs two sets', () async {
      final id = exercise(0).id;

      await Future.wait([store.logSet(id, _ten), store.logSet(id, _eight)]);

      expect(loggedKg(0), [60, 60, null]);
      expect(await countRows('WorkoutSet', 'isCompleted = 1'), 2);
    });

    test('and correcting at the same time keeps both', () async {
      await log(0);
      final first = exercise(0).sets.first.id;

      await Future.wait([
        store.logSet(exercise(0).id, _eight),
        store.correctSet(
          exercise(0).id,
          first,
          const SetEntry.strength(reps: 10, kg: 65),
        ),
      ]);

      expect(loggedKg(0), [65, 60, null]);
      // A later set was logged, so its weight stays the planned one.
      expect(plannedKg(0).last, 60);
    });

    test('correcting the latest set changes what is planned next', () async {
      await log(0);
      final rest = store.rest!;

      pass(const Duration(seconds: 20));
      await store.correctSet(
        exercise(0).id,
        exercise(0).sets.first.id,
        const SetEntry.strength(reps: 10, kg: 55),
      );

      expect(plannedKg(0), [60, 55, 55]);
      expect(store.rest!.endsAt, rest.endsAt);
      expect(store.current!.lastLoggedAt, isNot(now));
    });

    test('an added set plans the last logged weight', () async {
      await log(1, const SetEntry.strength(reps: 10, kg: 80));

      await store.addSet(exercise(1).id);

      expect(plannedKg(1), [60, 80]);
    });

    test('after the last set the next unfinished exercise opens', () async {
      await store.selectExercise(exercise(1).id);
      await log(1);

      expect(store.current!.currentExerciseId, exercise(0).id);
      expect(store.rest, isNotNull);
    });

    test('there is no rest after the last set of the workout', () async {
      await log(1);
      await log(0);
      await log(0);
      await log(0);

      expect(store.rest, isNull);
      expect(exercise(0).isDone, isTrue);
    });

    test('a rest of 0 is none', () async {
      await store.discard();
      await store.start(
        _plan([
          _planned(_bench, [_ten, _ten], rest: 0),
        ]),
      );

      await log(0);

      expect(store.rest, isNull);
    });

    test('rest can be extended and skipped', () async {
      await log(0);
      final end = store.rest!.endsAt;

      store.extendRest();
      expect(store.rest!.endsAt, end.add(const Duration(seconds: 30)));
      store.skipRest();
      expect(store.rest, isNull);
      store.extendRest();

      expect(store.rest, isNull);
    });
  });

  test('cardio is logged with time and level and has no rest', () async {
    await store.start(
      _plan([
        _planned(_bike, [_ride]),
        _planned(_bench, [_ten]),
      ]),
    );
    await log(1);
    await store.startCardio(exercise(0).id);

    await log(0, const SetEntry.cardio(seconds: 620, level: 7));

    final logged = exercise(0).sets.single.logged!;
    expect((logged.seconds, logged.level, logged.kg), (620, 7, 0));
    expect((store.rest, store.cardio), (null, null));
  });

  test('the cardio clock pauses and goes on', () async {
    await store.start(
      _plan([
        _planned(_bike, [_ride]),
      ]),
    );
    final id = exercise(0).id;

    await store.startCardio(id);
    pass(const Duration(seconds: 40));
    await store.pauseCardio();
    pass(const Duration(seconds: 100));
    await store.startCardio(id);
    await store.startCardio(id);

    expect(store.cardio!.elapsed, const Duration(seconds: 40));
    expect(store.cardio!.runningSince, now);
  });

  test('a second clock pauses the first, also over a restart', () async {
    await store.start(
      _plan([
        _planned(_bike, [_ride]),
        _planned(_exercise('rower', ExerciseKind.cardio), [_ride]),
      ]),
    );
    final bike = exercise(0).id;
    final rower = exercise(1).id;

    await store.startCardio(bike);
    pass(const Duration(seconds: 40));
    await store.startCardio(rower);
    pass(const Duration(seconds: 10));
    await reopen();

    final first = store.cardioOf(bike)!;
    expect((first.elapsed.inSeconds, first.runningSince), (40, null));
    expect(store.cardio!.exerciseId, rower);
  });

  test('entered values stay until the plan of the set changes', () async {
    await store.start(_push);
    const turned = SetEntry.strength(reps: 5, kg: 70);
    store.keepDraft(exercise(0).sets[1], turned);
    store.keepDraft(exercise(1).sets[0], turned);
    expect(store.draftOf(exercise(0).sets[1]), turned);

    await log(0, const SetEntry.strength(reps: 10, kg: 65));
    expect(store.draftOf(exercise(0).sets[1]), isNull);
    expect(store.draftOf(exercise(1).sets[0]), turned);

    final undo = await store.removeExercise(exercise(1).id);
    await undo();
    expect(store.draftOf(exercise(1).sets[0]), isNull);
  });

  group('notifications', () {
    test('are asked for with the first rest, before it is scheduled', () async {
      await store.start(_push);
      await reopen();
      expect(alerts.asked, 0);

      await log(0);
      await pumpEventQueue();

      expect((alerts.asked, alerts.scheduledFirst), (1, false));
      expect(alerts.scheduled, store.rest!.endsAt);
    });

    test('are not asked for without a rest', () async {
      await store.start(
        _plan([
          _planned(_bench, [_ten], rest: 90),
        ]),
      );
      await log(0);
      await pumpEventQueue();

      expect(alerts.asked, 0);
    });

    test('that fail disturb neither the set nor the rest', () async {
      alerts.refusal = StateError('no permission');
      await store.start(_push);

      await log(0);
      await pumpEventQueue();

      expect(exercise(0).sets.first.logged, isNotNull);
      expect(store.rest, isNotNull);
      expect(alerts.scheduled, store.rest!.endsAt);
    });
  });

  group('the end of a rest', () {
    void run(void Function(FakeAsync time) body) => fakeAsync((time) {
      body(time);
      store.skipRest();
      time.flushMicrotasks();
    });

    /// Logs a set outside the fake time and restarts its rest inside it.
    void rested(FakeAsync time) {
      store.extendRest(0);
      time.elapse(const Duration(seconds: 1));
      pass(const Duration(seconds: 90));
      time.elapse(const Duration(seconds: 1));
    }

    setUp(() async {
      await store.start(_push);
      await log(0);
      alerts.calls.clear();
    });

    test('vibrates once while the app is open', () {
      run((time) {
        rested(time);
        time.elapse(const Duration(seconds: 2));

        expect(vibrations, 1);
        expect(alerts.calls, isNot(contains('show true')));
        expect(alerts.scheduled, isNull);
      });
    });

    test('shows a notification in the background', () {
      foreground = false;

      run((time) {
        rested(time);

        expect(vibrations, 0);
        expect(alerts.calls, contains('show true'));
      });
    });

    /// Lets the device notice the end only after [late].
    void sleptThrough(FakeAsync time, Duration late) {
      store.extendRest(0);
      pass(const Duration(seconds: 90) + late);
      time.elapse(const Duration(seconds: 1));
    }

    test('noticed late does not vibrate', () {
      run((time) {
        sleptThrough(time, const Duration(seconds: 30));

        expect(vibrations, 0);
        expect(store.rest, isNull);
      });
    });

    test('noticed late is still shown in the background', () {
      foreground = false;

      run((time) {
        sleptThrough(time, const Duration(seconds: 30));

        expect(alerts.calls, contains('show true'));
      });
    });

    test('noticed far too late is not shown at all', () {
      foreground = false;

      run((time) {
        sleptThrough(time, const Duration(minutes: 5));

        expect(alerts.calls, isNot(contains('show true')));
      });
    });

    test('does not vibrate when that is switched off', () {
      vibrationOn = false;

      run((time) {
        rested(time);

        expect(vibrations, 0);
      });
    });
  });

  group('the scheduled notification', () {
    setUp(() => store.start(_push));

    test('is due when the rest ends', () async {
      await log(0);

      expect(alerts.scheduled, store.rest!.endsAt);
      expect(alerts.calls.last, 'schedule true');
    });

    test('moves when the rest is extended', () async {
      await log(0);

      store.extendRest();
      await pumpEventQueue();

      expect(alerts.scheduled, now.add(const Duration(seconds: 120)));
    });

    test('is replaced by the next logged set', () async {
      await log(0);
      pass(const Duration(seconds: 40));

      await log(0);

      expect(alerts.scheduled, now.add(const Duration(seconds: 90)));
    });

    test('goes when the rest is skipped', () async {
      await log(0);

      store.skipRest();
      await pumpEventQueue();

      expect(alerts.scheduled, isNull);
    });

    test('goes when the workout is finished', () async {
      await log(0);

      await store.finish(const FinishDetails(minutes: 1));
      await pumpEventQueue();

      expect(alerts.scheduled, isNull);
    });

    test('goes when the workout is discarded', () async {
      await log(0);

      await store.discard();
      await pumpEventQueue();

      expect(alerts.scheduled, isNull);
    });

    test('is scheduled again for a rest that runs at start-up', () async {
      await log(0);
      final end = store.rest!.endsAt;
      pass(const Duration(seconds: 30));

      alerts.scheduled = null;
      await reopen();
      await pumpEventQueue();

      expect(alerts.scheduled, end);
    });

    test('left over from before is removed at start-up', () async {
      await log(0);
      pass(const Duration(minutes: 30));

      await reopen();
      await pumpEventQueue();

      expect(alerts.scheduled, isNull);
      expect(alerts.calls.last, 'cancel');
    });

    test('left over without a workout is removed at start-up', () async {
      await store.discard();
      alerts.scheduled = now;

      await store.load();
      await pumpEventQueue();

      expect(alerts.scheduled, isNull);
    });
  });

  group('changing exercises', () {
    setUp(() async {
      await benchedBefore([40]);
      await store.start(
        _plan([
          _planned(_squat, [_ten, _eight]),
          _planned(_deadlift, [_ten]),
        ]),
      );
    });

    List<String> names() => [
      for (final e in store.current!.exercises) e.exercise.id,
    ];

    test('swap replaces an exercise without logged sets', () async {
      await store.swapExercise(exercise(0).id, _bench);

      expect(names(), ['bench-press', 'deadlift']);
      expect(plannedKg(0), [40, 40]);
      expect([for (final s in exercise(0).sets) s.planned.reps], [10, 8]);
      expect(exercise(0).restSeconds, 90);
      expect(exercise(0).sets.first.last!.kg, 40);
      expect(store.current!.currentExerciseId, exercise(0).id);
    });

    test('swap keeps logged sets and adds the new one after it', () async {
      await log(0);

      await store.swapExercise(exercise(0).id, _bench);

      expect(names(), ['squat', 'bench-press', 'deadlift']);
      expect(exercise(0).isDone, isTrue);
      expect(exercise(1).sets, hasLength(1));
      expect(store.current!.currentExerciseId, exercise(1).id);
      expect(await countRows('WorkoutSet', 'isCompleted = 1'), 2);
    });

    test('swap between cardio and strength plans the usual sets', () async {
      await store.swapExercise(exercise(0).id, _bike);
      expect(exercise(0).sets.single.planned.seconds, 600);

      await store.swapExercise(exercise(0).id, _bench);

      expect(exercise(0).sets, hasLength(3));
      expect(plannedKg(0), [40, 40, 40]);
    });

    test('remove opens the next one and undo puts it back', () async {
      await log(0);
      final id = exercise(0).id;

      final undo = await store.removeExercise(id);
      expect(names(), ['deadlift']);
      expect(store.current!.currentExerciseId, exercise(0).id);
      await undo();
      await undo();

      expect(names(), ['squat', 'deadlift']);
      expect(store.current!.currentExerciseId, id);
      expect(loggedKg(0), [60, null]);
    });

    test('undo does nothing after the workout ended', () async {
      final undo = await store.removeExercise(exercise(0).id);
      await store.discard();

      await undo();

      expect(store.current, isNull);
    });

    test('removing the last exercise opens one that is unfinished', () async {
      await store.selectExercise(exercise(1).id);

      await store.removeExercise(exercise(1).id);

      expect(store.current!.currentExerciseId, exercise(0).id);
    });

    test('the only exercise can go and another one can come', () async {
      await store.removeExercise(exercise(1).id);
      await store.removeExercise(exercise(0).id);
      expect(store.current!.currentExerciseId, isNull);

      await store.addExercise(_bench);

      expect(exercise(0).sets, hasLength(3));
      expect(plannedKg(0), [40, 40, 40]);
      expect(exercise(0).restSeconds, 75);
      expect(store.current!.currentExerciseId, exercise(0).id);
    });

    test('an added exercise waits until the open one is done', () async {
      await store.addExercise(_bike);

      expect(exercise(2).sets.single.planned.seconds, 600);
      expect(store.current!.currentExerciseId, exercise(0).id);
    });
  });

  group('closing and opening the app', () {
    test('keeps the rest, the open exercise and the last set time', () async {
      await store.start(_push);
      await log(0);
      await store.selectExercise(exercise(1).id);
      final end = store.rest!.endsAt;
      final logged = now;

      pass(const Duration(seconds: 30));
      await reopen();

      expect(store.rest!.endsAt, end);
      expect(store.current!.lastLoggedAt, logged);
      expect(store.current!.currentExerciseId, exercise(1).id);
    });

    test('keeps the cardio clock', () async {
      await store.start(
        _plan([
          _planned(_bike, [_ride]),
        ]),
      );
      await store.startCardio(exercise(0).id);
      final since = now;

      pass(const Duration(minutes: 5));
      await reopen();

      expect(store.cardio!.runningSince, since);
      expect(store.cardio!.elapsed, Duration.zero);
    });

    test('drops what belongs to another workout', () async {
      await store.start(_push);
      await log(0);
      await service.clearActiveSession(deleteFromDb: true);
      await service.startFreeWorkout();

      await reopen();

      expect(store.rest, isNull);
      expect(store.current!.lastLoggedAt, isNull);
    });

    test('without a workout there is nothing', () async {
      await store.load();

      expect((store.current, store.rest, store.cardio), (null, null, null));
    });
  });

  test('a workout ended elsewhere ends the rest', () async {
    await store.start(_push);
    await log(0);
    var told = 0;
    store.addListener(() => told++);

    await service.completeWorkout();

    expect((store.current, store.rest), (null, null));
    expect(told, greaterThan(0));
  });

  group('finishing', () {
    setUp(() => store.start(_push));

    test('preview shows logged sets only', () async {
      pass(const Duration(minutes: 12, seconds: 1));
      expect(store.preview().exercises, isEmpty);
      expect(store.preview().minutes, 13);
      await log(0);

      final preview = store.preview(minutes: 40);

      expect((preview.minutes, preview.setCount), (40, 1));
      expect(preview.exercises.single.exercise.id, 'bench-press');
    });

    test('saves logged sets and ends after the chosen minutes', () async {
      final start = now;
      await log(0);
      pass(const Duration(minutes: 70));

      final past = await store.finish(
        const FinishDetails(minutes: 25, mood: 4, note: 'Good'),
      );

      expect((past.minutes, past.mood, past.note), (25, 4, 'Good'));
      expect((past.style, past.setCount), (CoverStyle.rings, 1));
      expect(store.current, isNull);
      expect(store.rest, isNull);
      expect(await countRows('WorkoutExercise'), 1);
      expect(await countRows('WorkoutSet'), 1);
      final stored = (await WorkoutDao().getWorkoutById(past.id))!;
      expect(stored.completedAt, start.add(const Duration(minutes: 25)));
      expect(stored.coverStyle, 'rings');
    });

    test('can end at the time of the last set', () async {
      final start = now;
      pass(const Duration(minutes: 20));
      await log(0);
      final last = store.current!.lastLoggedAt!;
      pass(const Duration(hours: 3));

      final past = await store.finish(
        FinishDetails(minutes: last.difference(start).inMinutes),
      );

      final stored = (await WorkoutDao().getWorkoutById(past.id))!;
      expect(stored.completedAt, last);
    });

    test('twice at once saves one workout', () async {
      await log(0);

      final results = await Future.wait([
        store.finish(const FinishDetails(minutes: 1)),
        store.finish(const FinishDetails(minutes: 1)),
      ]);

      expect(results.first, same(results.last));
      expect(await countRows('Workout'), 1);
    });

    test('hands the body weight to who saves it', () async {
      double? saved;
      store = newStore(saveWeight: (kg) async => saved = kg);
      await log(0);

      await store.finish(const FinishDetails(minutes: 1, bodyWeightKg: 78));

      expect(saved, 78);
    });

    test('keeps the workout if the body weight cannot be saved', () async {
      store = newStore(saveWeight: (kg) async => throw StateError('full'));
      await log(0);

      await store.finish(const FinishDetails(minutes: 1, bodyWeightKg: 78));

      expect(await countRows('Workout', 'status = 2'), 1);
    });

    test('is refused without a logged set', () async {
      await expectLater(
        store.finish(const FinishDetails(minutes: 1)),
        throwsStateError,
      );

      expect(store.current, isNotNull);
    });

    test('discard removes everything', () async {
      await log(0);

      await store.discard();

      expect((store.current, store.rest), (null, null));
      expect(await countRows('Workout'), 0);
      expect(await countRows('WorkoutSet'), 0);
      expect(store.preview, throwsStateError);
    });
  });

  group('different planned weights', () {
    final ramp = _plan([
      _planned(_bench, const [
        SetEntry.strength(reps: 10, kg: 60),
        SetEntry.strength(reps: 8, kg: 70),
        SetEntry.strength(reps: 6, kg: 80),
      ]),
    ]);

    test('every set keeps its own, also after a restart', () async {
      await store.start(ramp);
      await log(0, const SetEntry.strength(reps: 10, kg: 65));
      expect(plannedKg(0), [60, 70, 80]);

      await reopen();
      await log(0, const SetEntry.strength(reps: 8, kg: 72.5));

      expect(plannedKg(0), [60, 70, 80]);
    });

    test('the same ones still carry over after a restart', () async {
      await store.start(_push);
      await log(0, const SetEntry.strength(reps: 10, kg: 65));
      await reopen();
      expect(plannedKg(0), [60, 65, 65]);

      await log(0, const SetEntry.strength(reps: 8, kg: 67.5));
      await reopen();

      expect(plannedKg(0), [60, 60, 67.5]);
    });
  });

  group('without the rest timer', () {
    test('a set starts no rest and asks for nothing', () async {
      restTimer.value = false;
      await store.start(_push);

      await log(0);

      expect(store.rest, isNull);
      expect((alerts.scheduled, alerts.asked), (null, 0));
    });

    test('a running rest ends when it is switched off', () async {
      await store.start(_push);
      await log(0);

      restTimer.value = false;
      await pumpEventQueue();

      expect(store.rest, isNull);
      expect(alerts.scheduled, isNull);
      restTimer.value = true;
      await reopen();
      expect(store.rest, isNull);
    });

    test('a stored rest is not taken up', () async {
      await store.start(_push);
      await log(0);
      restTimer = ValueNotifier(false);

      await reopen();

      expect(store.rest, isNull);
      expect(alerts.scheduled, isNull);
    });
  });

  test('a moved exercise stays moved after a restart', () async {
    await store.start(_push);
    await log(0);
    final [bench, squat] = [for (final e in store.current!.exercises) e.id];

    await store.moveExercise(squat, 0);
    await reopen();

    expect([for (final e in store.current!.exercises) e.id], [squat, bench]);
    expect(store.current!.currentExerciseId, squat);
    expect(loggedKg(1), [60, null, null]);
  });

  test('kept plates are forgotten with a swap and the workout', () async {
    await store.start(_push);
    final [bench, squat] = [for (final e in store.current!.exercises) e.id];
    var told = 0;
    store.addListener(() => told++);
    store.keepPlates(bench, [20, 20]);
    store.keepPlates(squat, [10]);
    expect(store.platesOf(bench), [20, 20]);
    expect(told, 2);
    store.keepPlates(squat, null);
    expect(store.platesOf(squat), isNull);

    await store.swapExercise(bench, _deadlift);
    expect(store.platesOf(bench), isNull);

    store.keepPlates(squat, [10]);
    await store.discard();
    expect(store.platesOf(squat), isNull);
  });

  test('a changed exercise is read into the running workout', () async {
    final edits = ValueNotifier(0);
    final watching = RunningSessionStore(
      now: () => now,
      notifications: alerts,
      settings: restTimer,
      isRestTimerOn: () => true,
      defaultRestSeconds: () => 75,
      exerciseEdits: edits,
    );
    stores.add(watching);
    await watching.start(_push);
    expect(watching.current!.exercises.first.exercise.loadsPlates, isFalse);

    await ExerciseService.instance.setLoadsPlates('bench-press', true);
    edits.value++;
    await pumpEventQueue(times: 100);

    expect(watching.current!.exercises.first.exercise.loadsPlates, isTrue);
    await ExerciseService.instance.setLoadsPlates('bench-press', false);
  });
}
