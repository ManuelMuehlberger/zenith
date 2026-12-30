import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/dev/sample_session_store.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/session.dart';
import 'package:zenith/domain/stores.dart';

void main() {
  late DateTime time;
  late SampleStores stores;
  late SessionStore session;

  setUp(() {
    time = DateTime(2026, 12, 22, 18);
    stores = SampleStores(now: () => time);
    session = stores.session;
  });

  SessionExercise exercise(int index) => session.current!.exercises[index];
  WorkoutPlan push() => stores.plans.plans.first;

  test('a set is logged, the rest starts and the weight carries on', () async {
    await session.start(push());
    await session.logSet(
      exercise(0).id,
      const SetEntry.strength(reps: 6, kg: 65),
    );

    expect(exercise(0).sets[0].logged!.kg, 65);
    expect((exercise(0).sets[1].planned.kg, 8), (65, 8));
    expect(session.current!.lastLoggedAt, time);
    expect(session.rest!.endsAt, time.add(const Duration(seconds: 120)));
  });

  test('the rest is extended, skipped and kept for 10 seconds', () async {
    await session.start(push());
    await session.logSet(
      exercise(0).id,
      const SetEntry.strength(reps: 8, kg: 60),
    );
    session.extendRest();
    expect(session.rest!.endsAt, time.add(const Duration(seconds: 150)));

    time = time.add(const Duration(seconds: 160));
    expect(session.rest, isNotNull);
    time = time.add(const Duration(seconds: 1));
    expect(session.rest, isNull);
    session.extendRest();
    expect(session.rest, isNull);

    await session.logSet(
      exercise(0).id,
      const SetEntry.strength(reps: 8, kg: 60),
    );
    session.skipRest();
    expect(session.rest, isNull);
  });

  test('after the last set the next exercise opens', () async {
    await session.start(push());
    for (var i = 0; i < 5; i++) {
      await session.logSet(
        exercise(0).id,
        const SetEntry.strength(reps: 8, kg: 60),
      );
    }

    expect(exercise(0).isDone, isTrue);
    expect(session.current!.currentExerciseId, exercise(1).id);
    await session.selectExercise(exercise(3).id);
    expect(session.current!.currentExerciseId, exercise(3).id);
  });

  test('sets are corrected and added', () async {
    await session.start(push());
    final id = exercise(0).id;
    await session.correctSet(
      id,
      exercise(0).sets[0].id,
      const SetEntry.strength(reps: 3, kg: 1),
    );
    await session.addSet(id);

    expect(exercise(0).sets, hasLength(5));
    expect(exercise(0).sets[0].logged!.reps, 3);
    expect(exercise(0).sets.last.planned.reps, 8);
  });

  test('swapping keeps the logged sets', () async {
    await session.start(push());
    final row = stores.exercises.byId('barbell-row')!;
    await session.swapExercise(exercise(1).id, row);
    expect(exercise(1).exercise.id, 'barbell-row');
    expect(session.current!.exercises, hasLength(4));

    await session.logSet(
      exercise(0).id,
      const SetEntry.strength(reps: 8, kg: 60),
    );
    await session.swapExercise(exercise(0).id, row);
    expect(session.current!.exercises, hasLength(5));
    expect(exercise(0).sets, hasLength(1));
    expect(session.current!.currentExerciseId, exercise(1).id);
    expect(
      (stores.session as SampleSessionStore).data.switches.map(
        (made) => made.to,
      ),
      ['barbell-row', 'barbell-row'],
    );
  });

  test('an added exercise is done as usual, a swapped one is not', () async {
    await session.startEmpty();
    await session.addExercise(stores.exercises.byId('bench-press')!);
    expect(exercise(0).sets, hasLength(4));

    await session.swapExercise(
      exercise(0).id,
      stores.exercises.byId('barbell-row')!,
    );
    expect(exercise(0).sets, hasLength(3));
  });

  test('an exercise is added, removed and restored', () async {
    await session.startEmpty();
    expect(session.current!.currentExerciseId, isNull);
    expect(session.current!.name, 'Workout');

    await session.addExercise(stores.exercises.byId('bench-press')!);
    await session.addExercise(stores.exercises.byId('plank')!);
    expect(session.current!.currentExerciseId, exercise(0).id);

    final undo = await session.removeExercise(exercise(0).id);
    expect(session.current!.currentExerciseId, exercise(0).id);
    expect(session.current!.exercises, hasLength(1));
    await undo();
    expect(exercise(0).exercise.id, 'bench-press');
    expect(session.current!.currentExerciseId, exercise(0).id);
  });

  test('cardio counts while it runs and is logged without rest', () async {
    await session.startEmpty();
    await session.addExercise(stores.exercises.byId('treadmill')!);
    final id = exercise(0).id;

    await session.pauseCardio();
    expect(session.cardio, isNull);
    await session.startCardio(id);
    time = time.add(const Duration(seconds: 30));
    await session.pauseCardio();
    await session.startCardio(id);
    time = time.add(const Duration(seconds: 10));
    await session.pauseCardio();
    expect(session.cardio, isNull);
    expect(session.cardioOf(id)!.elapsed, const Duration(seconds: 40));

    await session.logSet(id, const SetEntry.cardio(seconds: 40, level: 3));
    expect(session.cardio, isNull);
    expect(session.rest, isNull);
  });

  test('only one workout runs, and it can be discarded', () async {
    await session.start(push());

    await expectLater(session.startEmpty(), throwsStateError);
    await session.discard();
    expect(session.current, isNull);
  });

  test('a past workout is repeated with its logged values', () async {
    final past = stores.history.workouts.first;
    await session.repeat(past);

    expect(exercise(0).sets.map((s) => s.planned.kg), [70, 70, 70, 70]);
    expect(session.current!.planId, past.planId);
  });

  test('an own picture stays with the workout that was done', () async {
    final plan = push();
    await session.start(
      WorkoutPlan(
        id: plan.id,
        name: plan.name,
        style: plan.style,
        color: plan.color,
        coverImage: 'cover_a.jpg',
        exercises: plan.exercises,
      ),
    );
    await session.logSet(exercise(0).id, exercise(0).sets.first.planned);
    final saved = await session.finish(const FinishDetails(minutes: 5));
    await session.repeat(saved);

    expect(saved.coverImage, 'cover_a.jpg');
    expect(session.current!.coverImage, 'cover_a.jpg');
  });

  test('preview and finish save what was logged', () async {
    await session.start(push());
    await session.logSet(
      exercise(0).id,
      const SetEntry.strength(reps: 8, kg: 60),
    );
    time = time.add(const Duration(minutes: 30, seconds: 1));

    final preview = session.preview();
    expect(preview.minutes, 31);
    expect(preview.exercises.single.sets, hasLength(1));

    final saved = await session.finish(
      const FinishDetails(minutes: 40, mood: 4, note: 'ok', bodyWeightKg: 80),
    );
    expect((saved.minutes, saved.mood, saved.note), (40, 4, 'ok'));
    expect(stores.history.workouts, hasLength(52));
    expect(stores.insights.bodyWeight(Timeframe.days7).latestKg, 80);
    expect(session.current, isNull);
  });

  test('different planned weights are kept', () async {
    final bench = stores.exercises.byId('bench-press')!;
    await session.start(
      WorkoutPlan(
        id: 'ramp',
        name: 'Ramp',
        style: push().style,
        color: push().color,
        exercises: [
          PlannedExercise(
            id: 'e',
            exercise: bench,
            restSeconds: 60,
            way: WeightWay.fixed,
            sets: const [
              SetEntry.strength(reps: 8, kg: 60),
              SetEntry.strength(reps: 8, kg: 70),
            ],
          ),
        ],
      ),
    );

    await session.logSet(
      exercise(0).id,
      const SetEntry.strength(reps: 8, kg: 65),
    );
    expect(exercise(0).sets[1].planned.kg, 70);

    await session.logSet(
      exercise(0).id,
      const SetEntry.strength(reps: 8, kg: 70),
    );
    expect(session.rest, isNull);
  });

  test('no rest while the timer is off', () async {
    await stores.profile.save(
      stores.profile.profile!.copyWith(restTimer: false),
    );
    await session.start(push());

    await session.logSet(
      exercise(0).id,
      const SetEntry.strength(reps: 8, kg: 60),
    );

    expect(session.rest, isNull);
  });

  test('moving and kept plates', () async {
    await session.start(push());
    final first = exercise(0).id;
    final second = exercise(1).id;
    session.keepPlates(first, [20]);
    expect(session.platesOf(first), [20]);

    await session.moveExercise(second, 0);

    expect([exercise(0).id, exercise(1).id], [second, first]);
    expect(session.current!.currentExerciseId, second);
    await session.swapExercise(
      first,
      stores.exercises.byId('squat') ?? stores.exercises.all.first,
    );
    expect(session.platesOf(first), isNull);
    session.keepPlates(second, [10]);
    session.keepPlates(second, null);
    expect(session.platesOf(second), isNull);
  });

  test('has no live card to take anything over from', () async {
    await session.start(push());
    final before = session.current;

    await session.catchUp();

    expect(session.current, same(before));
  });

  test('entered values of a removed exercise are dropped', () async {
    await session.start(push());
    final set = exercise(0).sets.first;
    session.keepDraft(set, const SetEntry.strength(reps: 5, kg: 70));
    expect(session.draftOf(set)!.kg, 70);

    final undo = await session.removeExercise(exercise(0).id);
    await undo();

    expect(session.draftOf(set), isNull);
  });

  test('knows where the exercises came from, also after a switch', () async {
    final stores = SampleStores();
    final session = stores.session;
    final plan = stores.plans.plans.first;
    await session.start(plan);
    final first = session.current!.exercises.first;
    expect(session.trace!.holders[first.id], plan.exercises.first.id);

    await session.swapExercise(first.id, stores.exercises.byId('front-squat')!);
    final switched = session.current!.exercises.first;
    expect(session.trace!.holders[switched.id], plan.exercises.first.id);

    await session.discard();
    expect(session.trace, isNull);
    await session.startEmpty();
    expect(session.trace, isNull);
  });

  test('a kind can be changed, and a warm-up passes no weight on', () async {
    await session.start(push());
    await session.setKind(
      exercise(0).id,
      exercise(0).sets.first.id,
      SetKind.warmUp,
    );
    final planned = exercise(0).sets[1].planned.kg;
    await session.logSet(
      exercise(0).id,
      const SetEntry.strength(reps: 8, kg: 30),
    );

    expect(exercise(0).sets.first.kind, SetKind.warmUp);
    expect(exercise(0).sets[1].planned.kg, planned);
    await session.addSet(exercise(0).id);
    expect(exercise(0).sets.last.kind, SetKind.normal);
  });

  test('adds a warm-up and a wind-down where they belong', () async {
    await session.start(push());
    await session.logSet(exercise(0).id, exercise(0).sets.first.planned);
    final count = exercise(0).sets.length;

    await session.addSet(exercise(0).id, kind: SetKind.warmUp);
    await session.addSet(exercise(0).id, kind: SetKind.windDown);

    expect(exercise(0).sets, hasLength(count + 2));
    expect(exercise(0).sets[1].kind, SetKind.warmUp);
    expect(exercise(0).sets.last.kind, SetKind.windDown);
  });

  test('removes the last open set, and undo puts it back', () async {
    await session.start(push());
    final ids = [for (final set in exercise(0).sets) set.id];

    final undo = await session.removeSet(exercise(0).id);

    expect(exercise(0).sets.map((set) => set.id), ids.take(ids.length - 1));
    await undo();
    expect(exercise(0).sets.map((set) => set.id), ids);
  });

  group('any set', () {
    List<double> kg() => [for (final s in exercise(0).sets) s.planned.kg];

    setUp(() => session.start(push()));

    test('a logged one takes its passed on weight with it', () async {
      final before = kg();
      await session.logSet(
        exercise(0).id,
        const SetEntry.strength(reps: 6, kg: 65),
      );
      final taken = kg();

      final undo = await session.removeSet(
        exercise(0).id,
        setId: exercise(0).sets.first.id,
      );

      expect(kg(), before.sublist(1));
      expect(session.rest, isNull);
      expect(session.current!.lastLoggedAt, isNull);
      await undo();
      expect(kg(), taken);
      expect(session.rest, isNotNull);
      expect(session.current!.lastLoggedAt, time);
    });

    test('with only the reps changed it takes the weight over', () async {
      final last = exercise(0).sets.last;
      await session.changeSet(
        exercise(0).id,
        last.id,
        SetEntry.strength(reps: 4, kg: last.planned.kg),
      );
      await session.addSet(exercise(0).id);
      expect(exercise(0).sets.last.hasOwnWeight, isFalse);
      await session.logSet(
        exercise(0).id,
        const SetEntry.strength(reps: 6, kg: 65),
      );

      expect(kg().skip(1).toSet(), {65});
      await session.removeSet(exercise(0).id, setId: exercise(0).sets.first.id);
      expect(exercise(0).sets.last.planned.reps, 4);
    });

    test('one changed ahead keeps its values', () async {
      final last = exercise(0).sets.last;
      await session.changeSet(
        exercise(0).id,
        last.id,
        const SetEntry.strength(reps: 4, kg: 40),
      );
      await session.logSet(
        exercise(0).id,
        const SetEntry.strength(reps: 6, kg: 65),
      );
      await session.addSet(exercise(0).id);

      final sets = exercise(0).sets;
      expect(
        (sets[sets.length - 2].planned.kg, sets.last.planned.kg),
        (40, 40),
      );
      expect((sets.last.goalReps, sets.last.hasOwnReps), (4, true));
      expect(sets[1].planned.kg, 65);
    });
  });

  test('the first workout after a break offers to start lighter', () async {
    var now = DateTime(2026, 12, 22, 18);
    final stores = SampleStores(now: () => now);
    now = DateTime(2027, 4, 22, 18);
    final plan = stores.plans.plans.first;
    await stores.session.start(plan);
    SessionExercise first() => stores.session.current!.exercises.first;
    final chosen = first().sets.first.planned.kg;
    await stores.session.chooseLighter(0);
    final asBefore = first().sets.first.planned.kg;

    expect(stores.session.lighter?.percent, 0);
    expect(chosen, lessThan(asBefore));
    await stores.session.chooseLighter(20);
    expect(first().sets.first.planned.kg, lessThan(chosen));

    await stores.session.logSet(first().id, first().sets.first.planned);
    expect(stores.session.lighter, isNull);
  });
}
