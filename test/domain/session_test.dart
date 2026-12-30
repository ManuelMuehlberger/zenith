import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/session.dart';

void main() {
  SessionExercise exercise(SetEntry? logged) => SessionExercise(
    id: 'e',
    exercise: ExerciseInfo(
      id: 'bench',
      name: 'Bench press',
      kind: ExerciseKind.strength,
      equipment: Equipment.barbell,
    ),
    sets: [SessionSet(id: 's', planned: SetEntry(), logged: logged)],
    restSeconds: 120,
  );

  test('an exercise is done when every set is logged', () {
    expect(exercise(null).isDone, isFalse);
    expect(exercise(SetEntry()).isDone, isTrue);
    expect(exercise(null).sets.single.planned.kg, 0);
  });

  test('a cardio set is logged with a level where the exercise has one', () {
    int level(int planned, {int? last, bool logsLevel = true}) => cardioEntry(
      ExerciseInfo(
        id: 'row',
        name: 'Row',
        kind: ExerciseKind.cardio,
        equipment: Equipment.machine,
        logsLevel: logsLevel,
      ),
      SessionSet(
        id: 's',
        planned: const SetEntry(),
        last: last == null ? null : SetEntry.cardio(seconds: 60, level: last),
      ),
      SetEntry.cardio(seconds: 60, level: planned),
    ).level;

    expect(level(3, last: 7), 3);
    expect(level(0, last: 7), 7);
    expect(level(0), 5);
    expect(level(3, logsLevel: false), 0);
  });

  group('a set starts with', () {
    double start(
      Equipment equipment, {
      double planned = 0,
      double? last,
      WeightUnit unit = WeightUnit.kg,
    }) {
      final entry = strengthStart(
        ExerciseInfo(
          id: 'e',
          name: 'Exercise',
          kind: ExerciseKind.strength,
          equipment: equipment,
        ),
        SessionSet(
          id: 's',
          planned: SetEntry.strength(reps: 8, kg: planned),
          last: last == null ? null : SetEntry.strength(reps: 5, kg: last),
        ),
        unit,
      );
      expect(entry.reps, 8);
      return entry.kg;
    }

    test('the planned weight', () {
      expect(start(Equipment.barbell, planned: 60, last: 100), 60);
    });

    test('else the weight of the last time', () {
      expect(start(Equipment.barbell, last: 100), 100);
      expect(start(Equipment.bodyweight, last: 10), 10);
    });

    test('else the empty bar, and nothing without a bar', () {
      expect(start(Equipment.barbell), 20);
      expect(start(Equipment.barbell, last: 0), 20);
      expect(
        start(Equipment.barbell, unit: WeightUnit.lb),
        closeTo(20.41, .01),
      );
      expect(start(Equipment.dumbbell), 0);
    });
  });

  test('a running workout with its timers', () {
    final start = DateTime(2026, 12, 22, 18);
    final workout = RunningWorkout(
      id: 'w',
      name: 'Push day',
      style: CoverStyle.mosaic,
      color: CoverColor.orange,
      startedAt: start,
      exercises: [exercise(null)],
      currentExerciseId: 'e',
    );
    final rest = RestTimer(startedAt: start, endsAt: start);
    final cardio = CardioClock(exerciseId: 'e', elapsed: Duration.zero);
    final details = FinishDetails(minutes: 50);

    expect(workout.lastLoggedAt, isNull);
    expect(rest.endsAt, rest.startedAt);
    expect(cardio.runningSince, isNull);
    expect(details.note, isEmpty);
  });

  test(
    'a break belongs to the exercise of its set, or to the next open one',
    () {
      SessionExercise of(String id, List<bool> logged) => SessionExercise(
        id: id,
        exercise: exercise(null).exercise,
        sets: [
          for (final (i, done) in logged.indexed)
            SessionSet(
              id: '$id$i',
              planned: const SetEntry(),
              logged: done ? const SetEntry() : null,
            ),
        ],
        restSeconds: 120,
      );
      String? owner(List<SessionExercise> exercises, String? setId) =>
          exerciseOfRest(
            RunningWorkout(
              id: 'w',
              name: 'Push day',
              style: CoverStyle.mosaic,
              color: CoverColor.orange,
              startedAt: DateTime(2026),
              exercises: exercises,
              currentExerciseId: 'c',
            ),
            setId,
          );
      final open = of('a', [true, false]);
      final done = of('b', [true]);
      final next = of('c', [false]);

      expect(owner([open, done, next], 'a0'), 'a');
      expect(
        owner([
          open,
          done,
          of('d', [false]),
          next,
        ], 'b0'),
        'd',
      );
      // Around to the first one.
      expect(owner([open, next, done], 'b0'), 'a');
      // The exercise of the set was taken out, or nothing is open.
      expect(owner([next], 'a0'), 'c');
      expect(owner([done], 'b0'), 'c');
    },
  );

  test('the next exercise is that of the break, the clock or the last set', () {
    SessionExercise of(String id, List<bool> logged) => SessionExercise(
      id: id,
      exercise: exercise(null).exercise,
      sets: [
        for (final (i, done) in logged.indexed)
          SessionSet(
            id: '$id$i',
            planned: const SetEntry(),
            logged: done ? const SetEntry() : null,
          ),
      ],
      restSeconds: 0,
    );
    RunningWorkout workout(List<SessionExercise> exercises) => RunningWorkout(
      id: 'w',
      name: 'Push day',
      style: CoverStyle.mosaic,
      color: CoverColor.orange,
      startedAt: DateTime(2026),
      exercises: exercises,
      currentExerciseId: 'c',
    );
    String? next(
      List<SessionExercise> exercises, {
      String? last,
      bool resting = false,
      String? clock,
    }) => nextExerciseId(
      workout(exercises),
      lastSetId: last,
      resting: resting,
      clockExerciseId: clock,
    );
    final a = of('a', [true, false]);
    final b = of('b', [true]);
    final c = of('c', [false]);
    final d = of('d', [false]);

    expect(next([a, b, c, d], last: 'a0'), 'a');
    // Done, so the one that follows, around to the first one.
    expect(next([a, b, c, d], last: 'b0'), 'c');
    expect(next([a, c, b], last: 'b0'), 'a');
    // A running clock goes before the last set, the break before both.
    expect(next([a, b, c, d], last: 'a0', clock: 'd'), 'd');
    expect(next([a, b, c, d], last: 'a0', clock: 'd', resting: true), 'a');
    // The last set is gone.
    expect(next([c, a, b], last: 'x'), 'c');
    // Before the first set and when all is done.
    expect(next([c, d], clock: 'd'), isNull);
    expect(next([b], last: 'b0'), isNull);

    String? up({required bool resting}) =>
        exerciseUp(workout([a, b, c]), resting: resting, restSetId: 'a0');
    expect((up(resting: true), up(resting: false)), ('a', 'c'));
  });

  test('a paused clock holds its time', () {
    final start = DateTime(2026, 12, 22, 18);
    final clock = CardioClock(
      exerciseId: 'c',
      elapsed: const Duration(seconds: 5),
      runningSince: start,
    );

    final paused = clock.pausedAt(start.add(const Duration(seconds: 10)));

    expect((paused.elapsed.inSeconds, paused.runningSince), (15, null));
    expect(paused.pausedAt(start), paused);
    // The clock of the device moved back.
    final back = clock.pausedAt(start.subtract(const Duration(hours: 1)));
    expect(back.elapsed.inSeconds, 5);
  });

  test('what was taken from last time holds, also without a weight', () {
    const set = SessionSet(
      id: 's',
      planned: SetEntry.strength(reps: 11, kg: 0),
      goalReps: 8,
      isPrefilled: true,
      last: SetEntry.strength(reps: 11, kg: 40),
    );
    final entry = strengthStart(
      const ExerciseInfo(
        id: 'e',
        name: 'Exercise',
        kind: ExerciseKind.strength,
        equipment: Equipment.barbell,
      ),
      set,
      WeightUnit.kg,
    );

    expect((entry.reps, entry.kg), (11, 0));
    expect(set.goalReps, 8);
    expect(const SessionSet(id: 's', planned: SetEntry(reps: 5)).goalReps, 5);
  });

  test('the set to remove is the last open one of several', () {
    SessionSet set(String id, {bool logged = false}) => SessionSet(
      id: id,
      planned: const SetEntry(),
      logged: logged ? const SetEntry() : null,
    );
    String? removable(List<SessionSet> sets) => removableSet(
      SessionExercise(
        id: 'e',
        exercise: exercise(null).exercise,
        sets: sets,
        restSeconds: 0,
      ),
    )?.id;

    expect(removable([set('a'), set('b')]), 'b');
    expect(removable([set('a'), set('b', logged: true)]), 'a');
    expect(removable([set('a', logged: true), set('b', logged: true)]), isNull);
    expect(removable([set('a')]), isNull);
  });

  test('a set is not changed ahead unless said', () {
    const set = SessionSet(id: 's', planned: SetEntry.strength(reps: 8, kg: 0));

    expect((set.hasOwnWeight, set.hasOwnReps), (false, false));
  });

  test('a workout with other weights keeps everything else', () {
    final set = SessionSet(
      id: 's',
      planned: const SetEntry.strength(reps: 8, kg: 60),
      last: const SetEntry.strength(reps: 6, kg: 62.5),
      goalReps: 10,
      isPrefilled: true,
      hasOwnReps: true,
    );
    final lighter = set.withPlanned(set.planned.copyWith(kg: 55));
    expect((lighter.planned.kg, lighter.goalReps), (55, 10));
    expect(
      (lighter.last, lighter.isPrefilled, lighter.hasOwnReps),
      (set.last, true, true),
    );

    final workout = RunningWorkout(
      id: 'w',
      planId: 'p',
      name: 'Push day',
      style: CoverStyle.mosaic,
      color: CoverColor.orange,
      startedAt: DateTime(2026),
      currentExerciseId: 'e',
      exercises: [exercise(null)],
    );
    final changed = workout.withExercises([
      workout.exercises.single.withSets([lighter]),
    ]);
    expect(
      (changed.id, changed.planId, changed.currentExerciseId),
      ('w', 'p', 'e'),
    );
    expect(changed.exercises.single.restSeconds, 120);
    expect(changed.exercises.single.sets.single, lighter);
  });
}
