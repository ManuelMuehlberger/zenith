import 'package:zenith/services/dao/workout_dao.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/data/session_store.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/live_card.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/session.dart';
import 'package:zenith/domain/stores.dart';
import 'package:zenith/services/database_helper.dart';
import 'package:zenith/services/workout_service.dart';
import 'package:zenith/services/workout_session_service.dart';

import '../helpers/fake_phone.dart';
import '../helpers/test_database.dart';

PlannedExercise _planned(
  String id,
  List<SetEntry> sets, {
  ExerciseKind kind = ExerciseKind.strength,
}) => PlannedExercise(
  id: id,
  exercise: ExerciseInfo(
    id: id,
    name: id,
    kind: kind,
    equipment: Equipment.barbell,
  ),
  sets: sets,
  restSeconds: 90,
);

const _ten = SetEntry.strength(reps: 10, kg: 60);
const _eight = SetEntry.strength(reps: 8, kg: 60);

WorkoutPlan _plan(List<PlannedExercise> exercises) => WorkoutPlan(
  id: 'push',
  name: 'Push day',
  style: CoverStyle.rings,
  color: CoverColor.steel,
  exercises: exercises,
);

final _push = _plan([
  _planned('bench-press', [_ten, _eight, _eight]),
  _planned('squat', [_ten]),
]);

final _ride = _plan([
  _planned('stationary-bike', const [
    SetEntry.cardio(seconds: 600, level: 5),
  ], kind: ExerciseKind.cardio),
  _planned('squat', [_ten]),
]);

final _twoRides = _plan([
  _planned('stationary-bike', const [
    SetEntry.cardio(seconds: 600, level: 5),
  ], kind: ExerciseKind.cardio),
  _planned('rowing-machine', const [
    SetEntry.cardio(seconds: 600, level: 5),
  ], kind: ExerciseKind.cardio),
]);

/// Taps on the live card, which mostly come while the app is closed: none may
/// be lost, counted twice or stored in another set.
void main() {
  useTestDatabase();

  final service = WorkoutSessionService.instance;
  late DateTime now;
  late FakePhone phone;
  late RunningSessionStore store;
  late ValueNotifier<bool> restTimer;
  late ValueNotifier<LiveTarget?> target;
  var isOpen = false;
  var isInFront = true;

  /// Starts the app without waiting for anything.
  void open() {
    store = RunningSessionStore(
      now: () => now,
      live: phone,
      isForeground: () => isInFront,
      isVibrationOn: () => true,
      defaultRestSeconds: () => 75,
      isRestTimerOn: () => restTimer.value,
      unit: () => WeightUnit.kg,
      settings: restTimer,
      liveTarget: target,
    );
    isOpen = true;
  }

  /// The process ends. Only the files and the card stay.
  Future<void> kill() async {
    await pumpEventQueue();
    store.dispose();
    phone.onTapped = null;
    await service.clearActiveSession();
    isOpen = false;
  }

  Future<void> reopen() async {
    if (isOpen) await kill();
    open();
    await store.load();
    await pumpEventQueue();
  }

  setUp(() async {
    isInFront = true;
    await WorkoutService.instance.loadData();
    now = DateTime(2026, 6, 1, 18);
    phone = FakePhone();
    restTimer = ValueNotifier(true);
    target = ValueNotifier(null);
    open();
    await store.load();
  });

  tearDown(() async {
    if (isOpen) await kill();
    service.clock = DateTime.now;
  });

  Future<void> start(WorkoutPlan plan) async {
    await store.start(plan);
    await pumpEventQueue();
  }

  void pass(int seconds) => now = now.add(Duration(seconds: seconds));

  bool tap(LiveAction action) => phone.tap(action, now);

  List<List<(int, double)?>> logged() => [
    for (final exercise in store.current!.exercises)
      [
        for (final set in exercise.sets)
          set.logged == null ? null : (set.logged!.reps, set.logged!.kg),
      ],
  ];

  /// Undoes [failWritesTo].
  Future<void> allowWrites() async {
    final db = await DatabaseHelper().database;
    for (final trigger in await db.query(
      'sqlite_master',
      where: "type = 'trigger'",
    )) {
      await db.execute('DROP TRIGGER ${trigger['name']}');
    }
  }

  Future<int> rowsDone() => countRows('WorkoutSet', 'isCompleted = 1');

  group('the card', () {
    test('follows the workout', () async {
      expect(phone.card, isNull);
      await start(_push);
      expect(phone.faceAt(now)['big'], '60 kg × 10');

      final id = store.current!.exercises.first.id;
      store.keepDraft(
        store.current!.exercises.first.sets.first,
        const SetEntry.strength(reps: 9, kg: 62.5),
      );
      await Future<void>.delayed(const Duration(milliseconds: 450));
      expect(phone.faceAt(now)['big'], '62.5 kg × 9');

      await store.logSet(id, _ten);
      await pumpEventQueue();
      expect(phone.modeAt(now), 'rest');
      expect(phone.state.rest, [
        now.millisecondsSinceEpoch,
        now.add(const Duration(seconds: 90)).millisecondsSinceEpoch,
      ]);

      store.skipRest();
      await pumpEventQueue();
      expect(phone.modeAt(now), 'work');

      await store.discard();
      await pumpEventQueue();
      expect(phone.card, isNull);
    });

    test('is sent once for one change', () async {
      await start(_push);
      phone.shown.clear();

      await store.logSet(store.current!.exercises.first.id, _ten);
      await pumpEventQueue();

      expect(phone.shown, hasLength(1));
    });

    test('is removed at the start without a workout', () async {
      phone.card = {};

      await reopen();

      expect(phone.card, isNull);
    });

    test('is about the break, not an exercise looked at', () async {
      await start(_push);
      final first = store.current!.exercises.first;
      await store.logSet(first.id, _ten);
      await store.selectExercise(store.current!.exercises[1].id);
      await pumpEventQueue();
      String up() =>
          ((phone.card!['steps']! as List).first as Map)['exercise'] as String;

      expect(store.current!.currentExerciseId, isNot(first.id));
      store.keepDraft(store.current!.exercises[1].sets.first, _ten);
      await Future<void>.delayed(const Duration(milliseconds: 450));
      expect(up(), first.id);

      store.skipRest();
      await pumpEventQueue();
      expect(up(), store.current!.exercises[1].id);
    });

    test('keeps saying that the rest is over', () async {
      await start(_push);
      tap(LiveAction.log);
      await pumpEventQueue();
      pass(600);

      await reopen();

      expect(phone.modeAt(now), 'over');
      expect(store.rest, isNull);
    });
  });

  group('a changed or removed set', () {
    String setId(int index) => store.current!.exercises.first.sets[index].id;
    String get() => store.current!.exercises.first.id;

    test('the lock screen shows and logs the changed values', () async {
      await start(_push);
      await store.changeSet(
        get(),
        setId(1),
        const SetEntry.strength(reps: 5, kg: 40),
      );
      tap(LiveAction.log);
      await pumpEventQueue();
      pass(1);
      expect(tap(LiveAction.skip), isTrue);
      await pumpEventQueue();
      expect(phone.faceAt(now)['big'], '40 kg × 5');
      await kill();

      pass(1);
      expect(tap(LiveAction.log), isTrue);
      await reopen();

      expect(logged().first, [(10, 60.0), (5, 40.0), null]);
      // The third one took over the first, not the changed one.
      expect(store.current!.exercises.first.sets[2].planned.kg, 40);
    });

    test('a removed next set leaves the card and ends nothing', () async {
      await start(_push);
      await store.logSet(get(), _ten);
      await pumpEventQueue();

      await store.removeSet(get(), setId: setId(1));
      await pumpEventQueue();

      expect(phone.modeAt(now), 'rest');
      expect(phone.step['set'], setId(1));
    });

    test('a tap for a removed set starts no break', () async {
      await start(_push);
      final gone = setId(0);
      tap(LiveAction.log);
      // Removed before the tap is taken over.
      await store.removeSet(get(), setId: gone);
      await pumpEventQueue();

      expect(store.rest, isNull);
      expect(store.current!.lastLoggedAt, isNull);
      expect(phone.modeAt(now), 'work');
    });

    test('removing the set of the break shows the next one', () async {
      await start(_push);
      await store.logSet(get(), _ten);
      await pumpEventQueue();
      phone.shown.clear();

      final undo = await store.removeSet(get(), setId: setId(0));
      await pumpEventQueue();

      expect(phone.shown, hasLength(1));
      expect(phone.modeAt(now), 'work');
      expect(phone.step['set'], setId(0));
      await undo();
      await pumpEventQueue();
      expect(phone.modeAt(now), 'rest');
    });
  });

  group('taps with the app closed', () {
    test('log sets across exercises, at their times', () async {
      await start(_push);
      await kill();

      pass(60);
      expect(tap(LiveAction.log), isTrue);
      pass(20);
      expect(tap(LiveAction.skip), isTrue);
      pass(40);
      expect(tap(LiveAction.log), isTrue);
      pass(100);
      expect(tap(LiveAction.log), isTrue);
      pass(10);
      expect(tap(LiveAction.extend), isTrue);
      final tapped = now;
      expect(phone.step['title'], 'Squat');
      pass(5);
      await reopen();

      expect(logged(), [
        [(10, 60), (8, 60), (8, 60)],
        [null],
      ]);
      expect(await rowsDone(), 3);
      expect(store.current!.currentExerciseId, store.current!.exercises[1].id);
      expect(
        store.current!.lastLoggedAt,
        tapped.subtract(const Duration(seconds: 10)),
      );
      expect(store.rest!.endsAt, tapped.add(const Duration(seconds: 110)));
      expect(phone.queue, isEmpty);
      expect(phone.modeAt(now), 'rest');
    });

    test('log the turned values, and the weight carries over', () async {
      await start(_push);
      store.keepDraft(
        store.current!.exercises.first.sets.first,
        const SetEntry.strength(reps: 9, kg: 62.5),
      );
      await Future<void>.delayed(const Duration(milliseconds: 450));
      await kill();

      tap(LiveAction.log);
      pass(100);
      expect(phone.faceAt(now)['big'], '62.5 kg × 8');
      pass(1);
      expect(tap(LiveAction.log), isTrue);
      await reopen();

      expect(logged().first, [(9, 62.5), (8, 62.5), null]);
      expect(
        phone.faceAt(now.add(const Duration(minutes: 5)))['big'],
        '62.5 kg × 8',
      );
    });

    test('right after another count once', () async {
      await start(_push);
      await kill();

      expect(tap(LiveAction.log), isTrue);
      expect(tap(LiveAction.log), isFalse);
      now = now.add(const Duration(milliseconds: 300));
      expect(tap(LiveAction.skip), isFalse);
      now = now.add(const Duration(milliseconds: 300));
      expect(tap(LiveAction.extend), isTrue);
      expect(tap(LiveAction.extend), isTrue);
      await reopen();

      expect(await rowsDone(), 1);
      expect(
        store.rest!.endsAt.difference(store.rest!.startedAt).inSeconds,
        150,
      );
    });

    test('on a card that is behind do not reach the next set', () async {
      await start(_push);
      await kill();
      final first = phone.step['set']! as String;

      tap(LiveAction.log);
      pass(2);
      expect(phone.tap(LiveAction.log, now, set: first), isFalse);
      await reopen();

      expect(await rowsDone(), 1);
    });

    test('count the cardio time from tap to tap', () async {
      await start(_ride);
      await kill();

      tap(LiveAction.start);
      pass(65);
      tap(LiveAction.pause);
      pass(300);
      tap(LiveAction.start);
      pass(30);
      expect(phone.modeAt(now), 'run');
      await reopen();
      expect(store.cardio!.elapsed, const Duration(seconds: 65));
      expect(
        store.cardio!.runningSince,
        now.subtract(const Duration(seconds: 30)),
      );
      await kill();

      tap(LiveAction.done);
      expect(phone.modeAt(now), 'work');
      await reopen();

      final done = store.current!.exercises.first.sets.single.logged!;
      expect((done.seconds, done.level), (95, 5));
      expect((store.cardio, store.rest), (null, null));
      expect(phone.step['title'], 'Squat');
    });

    test('leave the clock of another exercise running', () async {
      await start(_ride);
      final [bike, squat] = store.current!.exercises;
      await store.startCardio(bike.id);
      await store.selectExercise(squat.id);
      await kill();

      pass(200);
      tap(LiveAction.log);
      expect(
        (phone.step['title'], phone.modeAt(now)),
        ('Stationary Bike', 'run'),
      );
      pass(100);
      await reopen();
      expect(store.cardio!.elapsed, Duration.zero);
      await kill();
      tap(LiveAction.done);
      await reopen();

      final done = store.current!.exercises.first.sets.single.logged!;
      expect(done.seconds, 300);
    });

    test('that start a clock stop the other one at that time', () async {
      await start(_twoRides);
      final [bike, row] = store.current!.exercises;
      await store.startCardio(bike.id);
      await store.selectExercise(row.id);
      await kill();

      pass(100);
      tap(LiveAction.start);
      pass(500);
      await reopen();

      expect(store.cardio!.exerciseId, row.id);
      expect(store.cardioOf(bike.id)!.elapsed, const Duration(seconds: 100));
    });

    test('do not stop a rest that the app started later', () async {
      await start(_push);
      await store.logSet(store.current!.exercises.first.id, _ten);
      await pumpEventQueue();
      await kill();
      pass(10);
      tap(LiveAction.skip);
      final skip = phone.queue;
      phone.queue = [];
      pass(10);
      await reopen();
      await store.logSet(store.current!.exercises.first.id, _eight);
      await pumpEventQueue();

      phone.queue = skip;
      await store.catchUp();

      expect(store.rest!.startedAt, now);
    });

    test('start no rest without the rest timer', () async {
      restTimer.value = false;
      await start(_push);
      await kill();

      tap(LiveAction.log);
      expect(phone.modeAt(now), 'work');
      await reopen();

      expect(await rowsDone(), 1);
      expect(store.rest, isNull);
    });

    test('that logged everything are in the finished workout', () async {
      await start(_push);
      await kill();
      for (var i = 0; i < 4; i++) {
        tap(LiveAction.log);
        pass(100);
      }
      expect(phone.step['kind'], 'done');
      expect(phone.state.rest, isNull);
      await reopen();

      final past = await store.finish(const FinishDetails(minutes: 20));
      await pumpEventQueue();

      expect(past.setCount, 4);
      expect(phone.card, isNull);
    });
  });

  group('exactly once', () {
    test('when the app ended after the set was stored', () async {
      await start(_push);
      await kill();
      tap(LiveAction.log);
      final set = phone.queue.single;
      // The app starts, stores the set, and ends before it remembers the tap.
      await service.loadActiveSession();
      await service.logSet(set['exercise']! as String, (
        reps: 10,
        weight: 60,
        durationSeconds: null,
        difficulty: null,
      ), setId: set['set']! as String);
      pass(10);

      await reopen();

      expect(logged().first, [(10, 60), null, null]);
      expect(await rowsDone(), 1);
      expect(store.rest!.endsAt.difference(now).inSeconds, 80);
    });

    test('when the app ended before the phone dropped the taps', () async {
      await start(_push);
      await kill();
      final card = phone.card;
      tap(LiveAction.log);
      final queue = [...phone.queue];
      await reopen();
      store.skipRest();
      await kill();
      phone
        ..card = card
        ..queue = queue;

      await reopen();

      expect(await rowsDone(), 1);
      expect(store.rest, isNull);
      expect(phone.queue, isEmpty);
      expect(phone.modeAt(now), 'work');
    });

    test('a set that cannot be stored stays with the phone', () async {
      await start(_push);
      await kill();
      tap(LiveAction.log);
      pass(100);
      tap(LiveAction.log);
      await failWritesTo('WorkoutSet', operation: 'UPDATE');

      await reopen();
      expect(await rowsDone(), 0);
      expect(phone.queue, hasLength(2));
      // The card goes on where the taps led.
      expect(phone.faceAt(now)['line'], 'Set 3 of 3');

      await allowWrites();
      await store.catchUp();
      await pumpEventQueue();

      expect(await rowsDone(), 2);
      expect(phone.queue, isEmpty);
    });

    test('a workout does not end without a set it cannot store', () async {
      await start(_push);
      await store.logSet(store.current!.exercises.first.id, _ten);
      await pumpEventQueue();
      await failWritesTo('WorkoutSet', operation: 'UPDATE');
      pass(100);
      tap(LiveAction.log);
      await pumpEventQueue();

      const details = FinishDetails(minutes: 20);
      await expectLater(store.finish(details), throwsException);
      await expectLater(store.discard(), throwsException);
      await expectLater(store.catchUp(), throwsException);
      await pumpEventQueue();
      expect(store.current, isNotNull);
      expect(phone.card, isNotNull);
      expect(phone.queue, hasLength(1));

      await allowWrites();
      expect((await store.finish(details)).setCount, 2);
      await pumpEventQueue();
      expect(phone.card, isNull);
    });

    test('a workout ends all the same after a tap nobody can store', () async {
      await start(_push);
      await store.logSet(store.current!.exercises.first.id, _ten);
      await pumpEventQueue();
      pass(100);
      phone.tap(LiveAction.log, now, tell: false);
      phone.queue = [
        {...phone.queue.single, 'set': 'gone'},
        {'n': 'broken'},
      ];

      final past = await store.finish(const FinishDetails(minutes: 20));

      expect(past.setCount, 1);
    });

    test('a tap while the app starts', () async {
      await start(_push);
      await kill();
      tap(LiveAction.log);
      pass(100);
      open();
      final loading = store.load();
      tap(LiveAction.log);

      await loading;
      await pumpEventQueue();

      expect(await rowsDone(), 2);
      expect(phone.queue, isEmpty);
    });

    test('a tap while the app logs the same set', () async {
      await start(_push);

      await Future.wait([
        store.logSet(store.current!.exercises.first.id, _ten),
        Future.sync(() => tap(LiveAction.log)),
      ]);
      await pumpEventQueue();

      expect(await rowsDone(), 1);
      expect(phone.queue, isEmpty);
    });

    test('a set that is gone holds nothing back', () async {
      await start(_push);
      await kill();
      tap(LiveAction.log);
      pass(100);
      tap(LiveAction.log);
      phone.queue.first['set'] = 'gone';

      await reopen();

      expect(logged().first, [null, (8, 60), null]);
      expect(phone.queue, isEmpty);
    });

    test('a tap of another workout is dropped', () async {
      await start(_push);
      await kill();
      tap(LiveAction.log);
      phone.queue.single['workout'] = 'other';

      await reopen();

      expect(await rowsDone(), 0);
      expect(phone.queue, isEmpty);
    });
  });

  test('a tap with the app open counts at once', () async {
    await start(_push);
    var told = 0;
    store.addListener(() => told++);

    tap(LiveAction.log);
    await pumpEventQueue();

    expect(logged().first, [(10, 60), null, null]);
    expect(store.rest, isNotNull);
    expect(told, greaterThan(0));
    expect(phone.queue, isEmpty);
  });

  test(
    'a rest that a tap started asks for notifications once in front',
    () async {
      await start(_push);
      isInFront = false;
      tap(LiveAction.log);
      await pumpEventQueue();
      expect(phone.asked, isEmpty);

      isInFront = true;
      await store.catchUp();
      await store.catchUp();
      expect(phone.asked, [true]);
    },
  );

  test('a tap that opens the app sets the target', () {
    phone.onOpened!('finish');
    expect(target.value, LiveTarget.finish);
    phone.onOpened!('nonsense');
    expect(target.value, isNull);
  });

  test('the card and its taps go by what the sets start with', () async {
    await WorkoutDao().saveWithExercises(
      completedWorkout(
        now.subtract(const Duration(days: 1)),
        id: 'before',
        exercises: [
          exerciseWith([done(12, 80), done(11, 80)], workoutId: 'before'),
        ],
      ),
    );
    await start(
      _plan([
        _planned('bench-press', [_eight, _eight]),
      ]),
    );
    expect(phone.faceAt(now)['big'], '80 kg × 12');

    await kill();
    pass(60);
    expect(tap(LiveAction.log), isTrue);
    pass(20);
    expect(tap(LiveAction.skip), isTrue);
    pass(40);
    expect(tap(LiveAction.log), isTrue);
    await reopen();

    expect(logged(), [
      [(12, 80.0), (11, 80.0)],
    ]);
  });
}
