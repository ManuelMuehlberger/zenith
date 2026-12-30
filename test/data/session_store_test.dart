import 'dart:convert';

import 'package:zenith/services/exercise_switch_service.dart';
import 'package:zenith/services/exercise_service.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/data/rest_timer.dart';
import 'package:zenith/data/session_store.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/plan_changes.dart';
import 'package:zenith/domain/session.dart';
import 'package:zenith/domain/set_kind.dart';
import 'package:zenith/domain/stores.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/wording.dart';
import 'package:zenith/services/database_helper.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zenith/domain/usual_sets.dart';
import 'package:zenith/services/dao/workout_dao.dart';
import 'package:zenith/services/workout_service.dart';
import 'package:zenith/services/workout_session_service.dart';

import '../helpers/fake_phone.dart';
import '../helpers/test_database.dart';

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
  late FakePhone phone;
  late RunningSessionStore store;
  late bool foreground;
  late bool vibrationOn;
  late bool soundOn;
  late ValueNotifier<bool> restTimer;
  final stores = <RunningSessionStore>[];

  RunningSessionStore newStore({
    Future<void> Function(double)? saveWeight,
    WorkoutPlan? Function(String id)? planOf,
    UsualSets Function(ExerciseInfo exercise)? usual,
    DateTime? Function()? lastWorkout,
  }) {
    final created = RunningSessionStore(
      now: () => now,
      live: phone,
      isForeground: () => foreground,
      isVibrationOn: () => vibrationOn,
      isRestSoundOn: () => soundOn,
      defaultRestSeconds: () => 75,
      isRestTimerOn: () => restTimer.value,
      settings: restTimer,
      saveBodyWeight: saveWeight,
      planOf: planOf,
      usual: usual,
      lastWorkout: lastWorkout,
    );
    stores.add(created);
    return created;
  }

  setUp(() async {
    await WorkoutService.instance.loadData();
    now = DateTime(2026, 6, 1, 18);
    phone = FakePhone();
    foreground = true;
    vibrationOn = true;
    soundOn = false;
    restTimer = ValueNotifier(true);
    store = newStore();
    await store.load();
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
      // The sets start with last time, and "Goal" keeps the planned reps.
      expect([for (final set in exercise(0).sets) set.planned.reps], [5, 5, 5]);
      expect(plannedKg(0), [40, 45, 45]);
      expect([for (final set in exercise(0).sets) set.goalReps], [10, 8, 8]);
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

    test('twice before the first is stored logs the set once', () async {
      final id = exercise(0).id;

      await Future.wait([store.logSet(id, _ten), store.logSet(id, _eight)]);

      expect(loggedKg(0), [60, null, null]);
      expect(await countRows('WorkoutSet', 'isCompleted = 1'), 1);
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

  test('values that are not logged survive closing the app', () async {
    await store.start(_push);
    const turned = SetEntry.strength(reps: 6, kg: 62.5);
    store.keepDraft(exercise(0).sets.first, turned);
    store.keepDraft(exercise(1).sets.first, turned);
    store.keepDraft(exercise(1).sets.first, null);

    await reopen();

    final up = exercise(0).sets.first;
    expect((store.draftOf(up)?.reps, store.draftOf(up)?.kg), (6, 62.5));
    // Nothing of it counts as planned or entered ahead.
    expect((up.planned.reps, up.goalReps, up.hasOwnReps), (10, 10, false));
    expect(store.draftOf(exercise(1).sets.first), isNull);
  });

  test('changed values that cannot be read do not stop the start', () async {
    await store.start(_push);
    final id = exercise(0).sets.first.id;
    final preferences = await SharedPreferences.getInstance();
    final kept = jsonDecode(preferences.getString(SessionMemory.key)!) as Map;
    await preferences.setString(
      SessionMemory.key,
      jsonEncode({
        ...kept,
        'drafts': {
          id: [
            ['a'],
            <Object>[],
          ],
        },
      }),
    );

    await reopen();

    expect(store.current, isNotNull);
    expect(store.draftOf(exercise(0).sets.first), isNull);
  });

  group('the permission for notifications', () {
    test('is asked for with every set, the phone asks once', () async {
      await store.start(_push);
      await reopen();
      expect(phone.asked, isEmpty);

      await log(0);
      await log(1);
      await pumpEventQueue();

      expect(phone.asked, [true, true]);
    });

    test('that fails disturbs neither the set nor the rest', () async {
      await store.start(_push);
      phone.failure = StateError('no permission');

      await log(0);
      await pumpEventQueue();

      expect(exercise(0).sets.first.logged, isNotNull);
      expect(store.rest, isNotNull);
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
    });

    test('vibrates once while the app is open', () {
      run((time) {
        rested(time);
        time.elapse(const Duration(seconds: 2));

        expect(phone.vibrations, 1);
      });
    });

    test('is left to the phone in the background', () {
      foreground = false;

      run((time) {
        rested(time);

        expect(phone.vibrations, 0);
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

        expect(phone.vibrations, 0);
        expect(store.rest, isNull);
      });
    });

    test('does not vibrate when that is switched off', () {
      vibrationOn = false;

      run((time) {
        rested(time);

        expect(phone.vibrations, 0);
      });
    });

    test('has no sound until that is switched on', () {
      run((time) {
        rested(time);

        expect((phone.vibrations, phone.sounds), (1, 0));
      });
    });

    test('plays the sound once, also without the vibration', () {
      vibrationOn = false;

      run((time) {
        // Switched on while the rest runs.
        soundOn = true;
        rested(time);
        time.elapse(const Duration(seconds: 2));

        expect((phone.vibrations, phone.sounds), (0, 1));
      });
    });

    test('plays no sound in the background, late or after Skip', () {
      soundOn = true;

      run((time) {
        sleptThrough(time, const Duration(seconds: 30));
        store.skipRest();
        time.elapse(const Duration(minutes: 3));
      });
      foreground = false;
      run(rested);

      expect(phone.sounds, 0);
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
      expect([for (final s in exercise(0).sets) s.planned.reps], [5, 5]);
      expect([for (final s in exercise(0).sets) s.goalReps], [10, 8]);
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

    Future<List<(String, String)>> switched() async {
      final switches = ExerciseSwitchService.instance;
      await switches.load();
      return [for (final made in switches.switches) (made.from, made.to)];
    }

    test('a switch is noted, and a second one in a row replaces it', () async {
      await store.swapExercise(exercise(0).id, _bench);
      expect(await switched(), [('squat', 'bench-press')]);

      await store.swapExercise(exercise(0).id, _bike);

      expect(await switched(), [('squat', _bike.id)]);
    });

    test('switching back counts nothing', () async {
      final squat = exercise(0).exercise;
      await store.swapExercise(exercise(0).id, _bench);

      await store.swapExercise(exercise(0).id, squat);

      expect(await switched(), isEmpty);
    });

    test('an exercise with logged sets was done, so both count', () async {
      await store.swapExercise(exercise(0).id, _bench);
      await log(0);

      await store.swapExercise(exercise(0).id, _bike);

      expect(await switched(), [
        ('squat', 'bench-press'),
        ('bench-press', _bike.id),
      ]);
    });

    test('a discarded workout leaves no switch', () async {
      await store.swapExercise(exercise(0).id, _bench);

      await store.discard();

      expect(await switched(), isEmpty);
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

    test('an added exercise is done as the person usually does it', () async {
      await benchedBefore([40, 45]);
      final usual = newStore(
        usual: (_) => (
          sets: const [
            SetEntry.strength(reps: 12, kg: 0, kind: SetKind.warmUp),
            SetEntry.strength(reps: 8, kg: 0),
            SetEntry.strength(reps: 6, kg: 0),
          ],
          restSeconds: 150,
        ),
      );
      await usual.load();

      await usual.addExercise(_bench);

      // The fields start with last time, the goal is the usual one.
      final added = usual.current!.exercises.last;
      expect(
        [for (final set in added.sets) (set.kind, set.goalReps)],
        [(SetKind.warmUp, 12), (SetKind.normal, 8), (SetKind.normal, 6)],
      );
      expect(added.restSeconds, 150);
    });

    test('an added exercise waits until the open one is done', () async {
      await store.addExercise(_bike);

      expect(exercise(2).sets.single.planned.seconds, 600);
      expect(store.current!.currentExerciseId, exercise(0).id);
    });
  });

  group('what was changed today', () {
    List<String> changes([RunningSessionStore? of]) => [
      for (final change in planChanges(
        (of ?? store).trace!,
        (of ?? store).current!.exercises,
        _push,
      ))
        '${change.kind.name} ${change.exercise.id}',
    ];

    test('is told from the plan it was started from', () async {
      await store.start(_push);
      expect(changes(), isEmpty);

      final [bench, squat] = store.current!.exercises;
      await store.swapExercise(bench.id, _deadlift);
      await store.removeExercise(squat.id);

      expect(changes(), ['switched deadlift', 'removed squat']);
    });

    test('survives the end of the app', () async {
      await store.start(_push);
      final bench = store.current!.exercises.first;
      await store.logSet(bench.id, _ten);
      await store.swapExercise(bench.id, _deadlift);
      await store.logSet(store.current!.exercises[1].id, _ten);

      final next = newStore();
      await next.load();

      expect(changes(next), ['switched deadlift']);
    });

    test('a repeated workout is compared with its plan', () async {
      await store.start(_push);
      await store.logSet(store.current!.exercises.first.id, _ten);
      final done = await store.finish(const FinishDetails(minutes: 10));

      store = newStore(planOf: (id) => id == _push.id ? _push : null);
      await store.load();
      await store.repeat(done);

      // The squat was not part of it, so it was not left out today.
      expect(changes(), isEmpty);
      final [bench] = store.current!.exercises;
      await store.swapExercise(bench.id, _deadlift);
      expect(changes(), ['switched deadlift']);
    });

    test('there is none without a plan, or once the workout is gone', () async {
      await store.startEmpty();
      expect(store.trace, isNull);
      await store.discard();

      await store.start(_push);
      expect(store.trace, isNotNull);
      await store.discard();
      expect(store.trace, isNull);
      await store.startEmpty();
      expect(store.trace, isNull);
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
      // The break stays with the set it follows.
      expect(exerciseOfRest(store.current!, store.restSetId), exercise(0).id);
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
    test('a set starts no rest, and the phone knows that', () async {
      restTimer.value = false;
      await store.start(_push);

      await log(0);

      expect(store.rest, isNull);
      await pumpEventQueue();
      expect(phone.state.rest, isNull);
    });

    test('a running rest ends when it is switched off', () async {
      await store.start(_push);
      await log(0);

      restTimer.value = false;
      await pumpEventQueue();

      expect(store.rest, isNull);
      await pumpEventQueue();
      expect(phone.state.rest, isNull);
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
      await pumpEventQueue();
      expect(phone.state.rest, isNull);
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

  group('quiet time', () {
    test('starts with the workout, then with each set', () async {
      expect(store.quiet, isNull);
      await store.start(_push);
      expect(store.quiet, (since: now, asked: false));

      pass(const Duration(minutes: 5));
      await log(0);

      expect(store.quiet, (since: now, asked: false));
    });

    test('a question and "Keep going" outlive the app', () async {
      await store.start(_push);
      await log(0);
      final logged = now;
      await store.markAsked(store.quiet!.since);
      await reopen();
      expect(store.quiet, (since: logged, asked: true));

      pass(const Duration(hours: 2));
      await store.keepGoing();
      await reopen();

      expect(store.quiet, (since: now, asked: false));
      expect((phone.card!['remind']! as Map)['kept'], isNotNull);
    });

    test('counts a running cardio clock from 3 hours on', () async {
      await store.start(
        _plan([
          _planned(_bike, [_ride], rest: 0),
        ]),
      );
      await store.startCardio(exercise(0).id);

      expect(store.quiet!.since, now.add(const Duration(hours: 3)));
    });

    test('is gone with a finished and a discarded workout', () async {
      await store.start(_push);
      await log(0);
      await store.keepGoing();
      await store.finish(const FinishDetails(minutes: 10));
      expect(store.quiet, isNull);
      expect(phone.card, isNull);

      await store.start(_push);
      await store.keepGoing();
      pass(const Duration(minutes: 1));
      await store.discard();
      expect(store.quiet, isNull);
      expect(await SessionMemory.read(), isNull);
    });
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
      live: phone,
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

  group('kinds of sets', () {
    const warmUp = SetEntry.strength(reps: 10, kg: 20, kind: SetKind.warmUp);

    setUp(
      () => store.start(
        _plan([
          _planned(_bench, [warmUp, _eight, _eight]),
        ]),
      ),
    );

    test('a warm-up passes no weight on and takes none', () async {
      await log(0, const SetEntry.strength(reps: 10, kg: 25));
      expect(plannedKg(0), [20, 60, 60]);

      await log(0, const SetEntry.strength(reps: 8, kg: 70));
      // The logged set keeps what was planned for it.
      expect(plannedKg(0), [20, 60, 70]);
    });

    test('a new kind is stored at once and moves nothing', () async {
      final id = exercise(0).sets[1].id;

      await store.setKind(exercise(0).id, id, SetKind.windDown);

      expect(exercise(0).sets[1].id, id);
      expect(exercise(0).sets[1].kind, SetKind.windDown);
      expect(plannedKg(0), [20, 60, 60]);
      expect(await countRows('WorkoutSet', "kind = 'windDown'"), 1);
      await reopen();
      expect(
        [for (final set in exercise(0).sets) set.kind],
        [SetKind.warmUp, SetKind.windDown, SetKind.normal],
      );
    });

    test('an added set is a normal one, before a wind-down', () async {
      await store.setKind(
        exercise(0).id,
        exercise(0).sets.last.id,
        SetKind.windDown,
      );

      await store.addSet(exercise(0).id);

      expect(
        [for (final set in exercise(0).sets) set.kind],
        [SetKind.warmUp, SetKind.normal, SetKind.normal, SetKind.windDown],
      );
    });
  });

  group('adding and removing sets', () {
    const warmUp = SetEntry.strength(reps: 10, kg: 20, kind: SetKind.warmUp);

    setUp(
      () => store.start(
        _plan([
          _planned(_bench, [_eight, _eight]),
          _planned(_squat, [_ten]),
        ]),
      ),
    );

    List<SetKind> kinds() => [for (final set in exercise(0).sets) set.kind];

    test(
      'a warm-up goes before the first open set, a wind-down last',
      () async {
        await log(0);
        await store.addSet(exercise(0).id, kind: SetKind.windDown);
        await store.addSet(exercise(0).id, kind: SetKind.warmUp);

        expect(kinds(), [
          SetKind.normal,
          SetKind.warmUp,
          SetKind.normal,
          SetKind.windDown,
        ]);
        // Without one of last time, like the last normal set.
        final added = exercise(0).sets[1];
        expect((added.planned.kg, added.planned.reps), (60, 8));
        await reopen();
        expect(kinds()[1], SetKind.warmUp);
      },
    );

    test('a warm-up starts as it did last time', () async {
      await store.addSet(exercise(0).id, kind: SetKind.warmUp);
      await store.logSet(exercise(0).id, warmUp);
      await log(0);
      await store.finish(const FinishDetails(minutes: 30));
      await store.start(
        _plan([
          _planned(_bench, [_eight]),
        ]),
      );

      await store.addSet(exercise(0).id, kind: SetKind.warmUp);

      final added = exercise(0).sets.first;
      expect((added.planned.kg, added.planned.reps), (20, 10));
    });

    test('removes the last open set, and undo puts it back', () async {
      final ids = [for (final set in exercise(0).sets) set.id];

      final undo = await store.removeSet(exercise(0).id);

      expect([for (final set in exercise(0).sets) set.id], [ids.first]);
      expect(await countRows('WorkoutSet'), 2);
      await undo();
      await reopen();
      expect([for (final set in exercise(0).sets) set.id], ids);
      expect(await countRows('WorkoutSet'), 3);
    });

    test('the only set stays', () async {
      await store.selectExercise(exercise(1).id);

      await (await store.removeSet(exercise(1).id))();

      expect(exercise(1).sets, hasLength(1));
    });

    test('an exercise done with it gives way, until undo', () async {
      final id = exercise(0).id;
      await log(0);

      final undo = await store.removeSet(id);

      expect(exercise(0).isDone, isTrue);
      expect(store.current!.currentExerciseId, exercise(1).id);
      await undo();
      expect(store.current!.currentExerciseId, id);
      expect(exercise(0).sets, hasLength(2));
    });
  });

  group('any set of an exercise', () {
    const warmUp = SetEntry.strength(reps: 10, kg: 20, kind: SetKind.warmUp);
    const heavy = SetEntry.strength(reps: 6, kg: 70);

    setUp(
      () => store.start(
        _plan([
          _planned(_bench, [warmUp, _eight, _eight, _eight]),
          _planned(_squat, [_ten, _ten]),
        ]),
      ),
    );

    List<String> ids([int index = 0]) => [
      for (final set in exercise(index).sets) set.id,
    ];
    SessionSet at(int index, [int of = 0]) => exercise(of).sets[index];
    Future<Undo> remove(int index, [int of = 0]) =>
        store.removeSet(exercise(of).id, setId: at(index, of).id);
    Future<void> change(int index, SetEntry entry) =>
        store.changeSet(exercise(0).id, at(index).id, entry);
    List<int> plannedReps() => [
      for (final set in exercise(0).sets) set.planned.reps,
    ];
    // What a set is, to tell that Undo brought all of it back.
    List<Object?> all(int of) => [
      for (final set in exercise(of).sets)
        (
          set.id,
          set.kind,
          set.planned.kg,
          set.planned.reps,
          set.goalReps,
          set.logged?.kg,
          set.logged?.reps,
          set.hasOwnWeight,
        ),
    ];

    test('every set can go, and Undo brings each back as it was', () async {
      await log(0, warmUp);
      await log(0, heavy);
      for (var index = 0; index < 4; index++) {
        final before = all(0);
        final gone = at(index).id;

        final undo = await remove(index);

        expect(ids(), isNot(contains(gone)));
        expect(ids(), hasLength(3));
        await undo();
        expect(all(0), before, reason: 'set $index');
        await reopen();
        expect(all(0), before, reason: 'set $index after a restart');
      }
    });

    test('the names and kinds follow', () async {
      await remove(2);
      expect(exercise(0).kinds, [
        SetKind.warmUp,
        SetKind.normal,
        SetKind.normal,
      ]);
      expect(setName(exercise(0).kinds, 2), 'Set 2');
      await remove(0);
      expect(exercise(0).kinds, [SetKind.normal, SetKind.normal]);
    });

    test('the only one left stays, also a logged one', () async {
      await store.selectExercise(exercise(1).id);
      await log(1);
      await remove(1, 1);

      await (await remove(0, 1))();

      expect(exercise(1).sets, hasLength(1));
      expect(await countRows('WorkoutSet'), 5);
    });

    test('without its last open set an exercise is finished', () async {
      await log(0, warmUp);
      await log(0);
      await log(0);
      final id = exercise(0).id;

      final undo = await remove(3);

      expect(exercise(0).isDone, isTrue);
      expect(store.current!.currentExerciseId, exercise(1).id);
      // Another set is logged in between.
      await log(1);
      await undo();
      expect(exercise(0).isDone, isFalse);
      expect(store.current!.currentExerciseId, id);
      expect(at(0, 1).logged, isNotNull);
    });

    test('removing a logged one of a finished exercise stays there', () async {
      await log(0, warmUp);
      for (var i = 0; i < 3; i++) {
        await log(0);
      }
      await store.selectExercise(exercise(0).id);

      await remove(1);

      expect(store.current!.currentExerciseId, exercise(0).id);
      expect(exercise(0).isDone, isTrue);
    });

    test('a logged weight goes with its removed set', () async {
      await log(0, warmUp);
      await log(0, heavy);
      expect(plannedKg(0), [20, 60, 70, 70]);

      final undo = await remove(1);

      expect(plannedKg(0), [20, 60, 60]);
      expect(await countRows('WorkoutSet', 'isCompleted = 1'), 1);
      await undo();
      expect(plannedKg(0), [20, 60, 70, 70]);
    });

    test('the break after the removed set ends, and Undo goes on', () async {
      await log(0, warmUp);
      await log(0);

      await remove(1);

      expect(store.rest, isNull);
      expect(store.current!.lastLoggedAt, now);
      await reopen();
      expect(store.rest, isNull);
    });

    test('Undo starts the break again, also with a restart between', () async {
      await log(0);
      final rest = store.rest!;
      await reopen();

      await (await remove(0))();

      expect(store.rest!.endsAt, rest.endsAt);
    });

    test('Undo leaves the break of a set logged since', () async {
      await log(0, warmUp);
      final undo = await remove(0);
      pass(const Duration(seconds: 20));
      await log(0);
      final rest = store.rest!;

      await undo();

      expect(store.rest!.endsAt, rest.endsAt);
      expect(store.current!.lastLoggedAt, now);
    });

    test('removing another set keeps the break', () async {
      await log(0, warmUp);
      await log(0);

      await remove(0);
      await remove(1);

      expect(store.rest, isNotNull);
    });

    test('the break ends when no set is left to do', () async {
      await store.selectExercise(exercise(1).id);
      await log(1);
      await log(1);
      await log(0, warmUp);
      await log(0);
      await log(0);
      expect(store.rest, isNotNull);

      final undo = await remove(3);

      expect(store.rest, isNull);
      await undo();
      expect(store.rest, isNotNull);
    });

    test('without a logged set there is no time of one', () async {
      await log(0, warmUp);

      final undo = await remove(0);

      expect(store.current!.lastLoggedAt, isNull);
      await undo();
      expect(store.current!.lastLoggedAt, now);
    });

    test('Undo after the workout ended does nothing', () async {
      final undo = await remove(1);
      await store.discard();

      await undo();

      expect(store.current, isNull);
      expect(await countRows('WorkoutSet'), 0);
    });

    test('a set changed ahead holds over a restart', () async {
      await change(2, const SetEntry.strength(reps: 5, kg: 62.5));
      await reopen();

      expect(plannedKg(0), [20, 60, 62.5, 60]);
      expect(plannedReps(), [10, 8, 5, 8]);
      expect(at(2).goalReps, 5);
      expect((at(2).hasOwnWeight, at(2).hasOwnReps), (true, true));
      expect(at(2).logged, isNull);
    });

    test('a changed weight keeps the goal of the reps', () async {
      await change(2, const SetEntry.strength(reps: 8, kg: 65));

      expect((at(2).planned.kg, at(2).goalReps), (65, 8));
      expect(at(2).hasOwnReps, isFalse);
    });

    test('a changed one takes over no logged weight, the others do', () async {
      await change(2, const SetEntry.strength(reps: 6, kg: 55));
      await change(3, const SetEntry.strength(reps: 8, kg: 50));
      await log(0, warmUp);

      await log(0, heavy);

      expect(plannedKg(0), [20, 60, 55, 50]);
      await store.correctSet(exercise(0).id, at(1).id, _ten);
      expect(plannedKg(0), [20, 60, 55, 50]);
    });

    test('with only the reps changed a set still takes it over', () async {
      await change(2, const SetEntry.strength(reps: 6, kg: 60));
      expect((at(2).hasOwnWeight, at(2).hasOwnReps), (false, true));
      await log(0, warmUp);
      await log(0, heavy);
      await reopen();

      expect(
        (at(2).planned.kg, at(2).planned.reps, at(2).goalReps),
        (70, 6, 6),
      );
      // The same weight as it starts with now is again the reps only.
      await change(2, const SetEntry.strength(reps: 5, kg: 70));
      await store.correctSet(exercise(0).id, at(1).id, _ten);
      expect((at(2).planned.kg, at(2).planned.reps), (60, 5));
    });

    test('a set added after one with changed reps takes over', () async {
      await change(3, const SetEntry.strength(reps: 5, kg: 60));
      await store.addSet(exercise(0).id);
      expect((at(4).planned.reps, at(4).hasOwnWeight), (5, false));

      await log(0, warmUp);
      await log(0, heavy);

      expect(plannedKg(0), [20, 60, 70, 70, 70]);
      expect(at(4).planned.reps, 5);
    });

    test('the unchanged sets go on taking it over', () async {
      await change(3, const SetEntry.strength(reps: 8, kg: 50));
      await log(0, warmUp);
      await log(0, heavy);
      await reopen();

      expect(plannedKg(0), [20, 60, 70, 50]);
    });

    test('a second change, and then it is logged as shown', () async {
      await change(1, const SetEntry.strength(reps: 6, kg: 50));
      await change(1, const SetEntry.strength(reps: 6, kg: 55));
      await log(0, warmUp);
      expect(
        (at(1).planned.kg, at(1).planned.reps, at(1).goalReps),
        (55, 6, 6),
      );

      await log(0, at(1).planned);

      expect((at(1).logged!.kg, at(1).logged!.reps), (55, 6));
      // Its weight is passed on like any logged one.
      expect(plannedKg(0), [20, 55, 55, 55]);
    });

    test('changes faster than they are written end at the last one', () async {
      await Future.wait([
        change(2, const SetEntry.strength(reps: 9, kg: 62.5)),
        change(2, _eight),
      ]);
      await reopen();

      expect((at(2).planned.kg, at(2).planned.reps), (60, 8));
    });

    test('the same values change nothing', () async {
      await change(2, _eight);
      await log(0, warmUp);
      await log(0, heavy);

      expect(plannedKg(0), [20, 60, 70, 70]);
    });

    test('a value kept for it is dropped', () async {
      store.keepDraft(at(2), const SetEntry.strength(reps: 3, kg: 90));

      await change(2, const SetEntry.strength(reps: 8, kg: 65));

      expect(store.draftOf(at(2)), isNull);
    });

    test('pounds are kept as entered', () async {
      final kg = 135 / weightIn(1, WeightUnit.lb);
      await change(2, SetEntry.strength(reps: 8, kg: kg));
      await reopen();

      expect(shownWeight(at(2).planned.kg, WeightUnit.lb), 135);
    });

    test('a logged set is not changed ahead', () async {
      await log(0, warmUp);

      await change(0, heavy);

      expect((at(0).logged!.kg, at(0).hasOwnWeight), (20, false));
    });

    test('a new kind keeps what was changed', () async {
      await change(2, const SetEntry.strength(reps: 5, kg: 40));

      await store.setKind(exercise(0).id, at(2).id, SetKind.windDown);
      await reopen();

      expect(at(2).kind, SetKind.windDown);
      expect((at(2).planned.kg, at(2).planned.reps), (40, 5));
    });

    test('removing a changed one and Undo keeps the change', () async {
      await change(2, const SetEntry.strength(reps: 5, kg: 40));
      final before = all(0);

      await (await remove(2))();

      expect(all(0), before);
    });

    test('a set added after a changed one is like it', () async {
      await change(3, const SetEntry.strength(reps: 5, kg: 40));

      await store.addSet(exercise(0).id);

      expect((at(4).planned.kg, at(4).planned.reps), (40, 5));
      await log(0, warmUp);
      await log(0, heavy);
      expect(plannedKg(0), [20, 60, 70, 40, 40]);
    });

    test('a set added after a changed, logged one takes over', () async {
      await change(3, const SetEntry.strength(reps: 5, kg: 40));
      await log(0, warmUp);
      await log(0);
      await log(0);
      await log(0, const SetEntry.strength(reps: 5, kg: 45));

      await store.addSet(exercise(0).id);

      expect((at(4).planned.kg, at(4).planned.reps), (45, 5));
      expect(at(4).hasOwnWeight, isFalse);
    });

    test('finishing and the plan see only what was logged', () async {
      await change(2, const SetEntry.strength(reps: 5, kg: 40));
      await log(0, warmUp);
      await log(0);
      await log(0);
      await remove(1);

      expect(
        [for (final set in store.preview().exercises.single.sets) set.kg],
        [20, 60],
      );
      final plan = _plan([
        _planned(_bench, [warmUp, _eight, _eight, _eight]),
        _planned(_squat, [_ten, _ten]),
      ]);
      expect(
        planChanges(store.trace!, store.current!.exercises, plan),
        isEmpty,
      );
      final done = await store.finish(const FinishDetails(minutes: 30));
      expect(done.exercises.single.sets, hasLength(2));
    });

    test('a workout of an earlier version of the app goes on', () async {
      await log(0, warmUp);
      final db = await DatabaseHelper().database;
      // What it stored of them, without the newer columns.
      await db.update('WorkoutSet', {
        'changedReps': null,
        'changedWeight': null,
      });
      await (await SharedPreferences.getInstance()).remove(SessionMemory.key);
      await reopen();

      await (await remove(0))();
      await change(1, const SetEntry.strength(reps: 8, kg: 65));

      expect(plannedKg(0), [20, 65, 60, 60]);
    });
  });

  group('the weight of the plan', () {
    PlannedExercise bench(WeightWay way, {int? top}) =>
        _planned(_bench, [_eight, _eight]).copyWith(way: way, topReps: top);

    Future<void> benched(
      String id, {
      required int daysAgo,
      required int reps,
      required double kg,
      String? templateId,
    }) => WorkoutDao().saveWithExercises(
      completedWorkout(
        now.subtract(Duration(days: daysAgo)),
        id: id,
        exercises: [
          exerciseWith([done(reps, kg), done(reps, kg)], workoutId: id),
        ],
      ).copyWith(templateId: templateId),
    );

    List<(int, double)> starts() => [
      for (final set in exercise(0).sets) (set.planned.reps, set.planned.kg),
    ];

    test('the last time of the same plan counts before a newer one', () async {
      await benched('own', daysAgo: 7, reps: 9, kg: 70, templateId: 'push');
      await benched('other', daysAgo: 1, reps: 5, kg: 90);

      await store.start(_plan([bench(WeightWay.last)]));

      expect(starts(), [(9, 70.0), (9, 70.0)]);
      expect(exercise(0).takesOverWeight, isTrue);
      await log(0, const SetEntry.strength(reps: 9, kg: 75));
      expect(starts()[1], (9, 75.0));
    });

    test('climbs once every set reached the upper number', () async {
      await benched('a', daysAgo: 1, reps: 12, kg: 80);

      await store.start(_plan([bench(WeightWay.climbs, top: 12)]));

      expect(starts(), [(8, 82.5), (8, 82.5)]);
      expect(exercise(0).topReps, 12);
      expect([for (final set in exercise(0).sets) set.goalReps], [8, 8]);
    });

    test('a fixed weight stays', () async {
      await benched('a', daysAgo: 1, reps: 12, kg: 80);

      await store.start(_plan([bench(WeightWay.fixed)]));

      expect(starts(), [(8, 60.0), (8, 60.0)]);
    });

    test('an added and a swapped in exercise start with last time', () async {
      await benched('a', daysAgo: 1, reps: 11, kg: 80);
      await store.startEmpty();

      await store.addExercise(_bench);

      expect(starts().first, (11, 80.0));
      await store.swapExercise(exercise(0).id, _squat);
      await store.swapExercise(exercise(0).id, _bench);
      expect(starts().first, (11, 80.0));
    });
  });

  group('after a break', () {
    /// A store whose last finished workout was [days] ago.
    Future<void> away(int days) async {
      store = newStore(lastWorkout: () => now.subtract(Duration(days: days)));
      await store.load();
    }

    /// The same, after the app was closed.
    Future<void> restart() async {
      for (final each in stores) {
        each.dispose();
      }
      stores.clear();
      await service.clearActiveSession();
      await away(121);
    }

    final plan = _plan([
      _planned(_bench, [
        const SetEntry.strength(reps: 8, kg: 60),
        const SetEntry.strength(reps: 8, kg: 60),
        const SetEntry.strength(reps: 8, kg: 60),
      ]),
      _planned(_squat, [const SetEntry.strength(reps: 5, kg: 100)]),
    ]);

    List<int> goals() => [for (final set in exercise(0).sets) set.goalReps];

    SessionSet ahead(int index) => exercise(0).sets[index];

    test('10% less is chosen at first, 20% and as before can be', () async {
      await away(121);
      await store.start(plan);

      expect(store.lighter, (days: 121, percent: 10));
      expect(plannedKg(0), [55, 55, 55]);
      expect(plannedKg(1), [90]);
      expect(goals(), [8, 8, 8]);

      await store.chooseLighter(20);
      expect(plannedKg(0), [47.5, 47.5, 47.5]);

      await store.chooseLighter(0);
      expect(plannedKg(0), [60, 60, 60]);
      expect(plannedKg(1), [100]);
    });

    test('without a break there is no offer', () async {
      await away(27);
      await store.start(plan);

      expect(store.lighter, isNull);
      expect(plannedKg(0), [60, 60, 60]);
      await store.chooseLighter(20);
      expect(plannedKg(0), [60, 60, 60]);
    });

    test('a weight changed by hand stays', () async {
      await away(121);
      await store.start(plan);
      // The set that is up has a draft, a coming one is stored.
      store.keepDraft(ahead(0), const SetEntry.strength(reps: 8, kg: 65));
      await store.changeSet(
        exercise(0).id,
        ahead(1).id,
        const SetEntry.strength(reps: 8, kg: 70),
      );
      store.keepDraft(ahead(2), const SetEntry.strength(reps: 12, kg: 55));

      await store.chooseLighter(20);

      expect(store.draftOf(ahead(0))!.kg, 65);
      expect(ahead(1).planned.kg, 70);
      // Only the reps of this one were changed.
      final third = store.draftOf(ahead(2))!;
      expect((third.reps, third.kg), (12, 47.5));
    });

    test('the choice and the entered values survive closing', () async {
      await away(121);
      await store.start(plan);
      await store.chooseLighter(20);
      store.keepDraft(ahead(0), const SetEntry.strength(reps: 8, kg: 52.5));
      await pumpEventQueue();

      await restart();

      expect(store.lighter, (days: 121, percent: 20));
      expect(plannedKg(0), [47.5, 47.5, 47.5]);
      expect(store.draftOf(ahead(0))!.kg, 52.5);
    });

    test('an offer that cannot be read does not stop the start', () async {
      await away(121);
      await store.start(plan);
      final preferences = await SharedPreferences.getInstance();
      final kept =
          jsonDecode(preferences.getString(SessionMemory.key)!)
              as Map<String, dynamic>;
      await preferences.setString(
        SessionMemory.key,
        jsonEncode({...kept, 'lighter': 'much'}),
      );

      await restart();

      expect(store.lighter, isNull);
      expect(plannedKg(0), [60, 60, 60]);
    });

    test('is gone after the first set, which the others follow', () async {
      await away(121);
      await store.start(plan);

      await log(0, const SetEntry.strength(reps: 8, kg: 50));

      expect(store.lighter, isNull);
      // Taken over as lifted, not made lighter once more.
      expect(plannedKg(0).sublist(1), [50, 50]);
      // The other exercise keeps what was chosen.
      expect(plannedKg(1), [90]);
    });

    test('a set added after the first one is as was lifted', () async {
      await away(121);
      await store.start(
        _plan([
          _planned(_bench, [_ten, const SetEntry.strength(reps: 8, kg: 70)]),
        ]),
      );
      await log(0, const SetEntry.strength(reps: 10, kg: 55));
      await log(0, const SetEntry.strength(reps: 8, kg: 62.5));

      await store.addSet(exercise(0).id);
      await store.addSet(exercise(0).id, kind: SetKind.warmUp);

      final added = [
        for (final set in exercise(0).sets)
          if (set.logged == null) set.planned.kg,
      ];
      expect(added, [62.5, 62.5]);
    });

    test('an added and a switched in exercise follow', () async {
      await benchedBefore([80]);
      await away(121);
      await store.start(
        _plan([
          _planned(_squat, [const SetEntry.strength(reps: 5, kg: 100)]),
        ]),
      );
      await store.chooseLighter(20);

      await store.addExercise(_bench);
      expect(plannedKg(1).first, 65);

      await store.swapExercise(exercise(0).id, _deadlift);
      await store.chooseLighter(0);
      expect(plannedKg(1).first, 80);
      await store.chooseLighter(20);
      expect(plannedKg(1).first, 65);
    });

    test('an empty workout offers it with its first weight', () async {
      await benchedBefore([80]);
      await away(121);
      await store.startEmpty();
      expect(store.lighter, isNull);

      await store.addExercise(_bench);

      expect(store.lighter?.percent, 10);
    });
  });
}
