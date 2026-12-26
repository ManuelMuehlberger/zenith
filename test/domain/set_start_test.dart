import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/dumbbells.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/history.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/set_start.dart';
import 'package:zenith/domain/wording.dart';

SetEntry _set(int reps, double kg, [SetKind kind = SetKind.normal]) =>
    SetEntry.strength(reps: reps, kg: kg, kind: kind);

final _plan = [_set(8, 60), _set(8, 60), _set(8, 60)];

List<SetStart> _starts(
  List<SetEntry> sets,
  List<SetEntry> last, {
  WeightWay way = WeightWay.last,
  int? topReps,
  Equipment equipment = Equipment.barbell,
  WeightUnit unit = WeightUnit.kg,
  Dumbbells? dumbbells,
}) => setStarts(
  sets,
  way: way,
  topReps: topReps,
  last: last,
  equipment: equipment,
  unit: unit,
  dumbbells: dumbbells,
);

List<(int, double)> _shown(List<SetStart> starts) => [
  for (final set in starts) (set.start.reps, set.start.kg),
];

PlannedExercise _bench(
  List<SetEntry> sets, {
  WeightWay way = WeightWay.last,
  int? topReps,
  ExerciseKind kind = ExerciseKind.strength,
}) => PlannedExercise(
  id: 'p',
  exercise: ExerciseInfo(
    id: 'bench',
    name: 'Bench press',
    kind: kind,
    equipment: Equipment.barbell,
  ),
  sets: sets,
  restSeconds: 90,
  way: way,
  topReps: topReps,
);

PastWorkout _past(
  String id,
  String? planId,
  List<SetEntry> sets, {
  String exercise = 'bench',
}) => PastWorkout(
  id: id,
  planId: planId,
  name: id,
  style: CoverStyle.rings,
  color: CoverColor.steel,
  startedAt: DateTime(2026, 12, 20),
  minutes: 30,
  exercises: [
    PastExercise(
      id: '$id-e',
      exercise: ExerciseInfo(
        id: exercise,
        name: exercise,
        kind: ExerciseKind.strength,
        equipment: Equipment.barbell,
      ),
      sets: sets,
    ),
  ],
);

void main() {
  test('without a last time every set starts as planned', () {
    for (final way in WeightWay.values) {
      final starts = _starts(_plan, const [], way: way, topReps: 12);

      expect(_shown(starts), [(8, 60.0), (8, 60.0), (8, 60.0)]);
      expect(starts.map((set) => set.isPlanned), everyElement(isTrue));
    }
  });

  group('as last time', () {
    test('each set takes the values of the same set, the goal reps stay', () {
      final starts = _starts(_plan, [_set(10, 70), _set(9, 70), _set(7, 65)]);

      expect(_shown(starts), [(10, 70.0), (9, 70.0), (7, 65.0)]);
      expect(starts.map((set) => set.goalReps), [8, 8, 8]);
      expect(starts.map((set) => set.isPlanned), everyElement(isFalse));
    });

    test('a further set goes with the last normal one, fewer are cut', () {
      expect(_shown(_starts(_plan, [_set(10, 70)])), [
        (10, 70.0),
        (10, 70.0),
        (10, 70.0),
      ]);
      expect(_shown(_starts([_set(8, 60)], [_set(10, 70), _set(9, 72.5)])), [
        (10, 70.0),
      ]);
    });

    test('warm-ups and wind-downs take their own, else the plan', () {
      final sets = [
        _set(10, 20, SetKind.warmUp),
        _set(6, 40, SetKind.warmUp),
        _set(8, 60),
        _set(15, 30, SetKind.windDown),
      ];

      final starts = _starts(sets, [_set(12, 25, SetKind.warmUp), _set(9, 70)]);

      expect(_shown(starts), [(12, 25.0), (6, 40.0), (9, 70.0), (15, 30.0)]);
    });

    test('cardio starts as planned', () {
      const ride = SetEntry.cardio(seconds: 600, level: 5);

      final starts = _starts(const [ride], [_set(8, 60)]);

      expect(starts.single.start, same(ride));
    });
  });

  group('climbs', () {
    List<SetStart> climb(
      List<SetEntry> last, {
      Equipment equipment = Equipment.barbell,
      WeightUnit unit = WeightUnit.kg,
      Dumbbells? dumbbells,
    }) => _starts(
      _plan,
      last,
      way: WeightWay.climbs,
      topReps: 12,
      equipment: equipment,
      unit: unit,
      dumbbells: dumbbells,
    );

    test('a step heavier with the lower reps once all have the upper', () {
      final starts = climb([_set(12, 80), _set(13, 80), _set(12, 75)]);

      expect(_shown(starts), [(8, 82.5), (8, 82.5), (8, 77.5)]);
    });

    test('as last time while one set has fewer', () {
      final starts = climb([_set(12, 80), _set(12, 80), _set(11, 80)]);

      expect(_shown(starts), [(12, 80.0), (12, 80.0), (11, 80.0)]);
    });

    test('as last time while a set is missing', () {
      final starts = climb([_set(12, 80), _set(12, 80)]);

      expect(_shown(starts), [(12, 80.0), (12, 80.0), (12, 80.0)]);
    });

    test('warm-ups do not have to reach it and are not made heavier', () {
      final starts = _starts(
        [_set(10, 20, SetKind.warmUp), _set(8, 60)],
        [_set(10, 20, SetKind.warmUp), _set(12, 60)],
        way: WeightWay.climbs,
        topReps: 12,
      );

      expect(_shown(starts), [(10, 20.0), (8, 62.5)]);
    });

    test('nothing added to the body is not made heavier', () {
      final at0 = climb([_set(12, 0)], equipment: Equipment.bodyweight);
      final at5 = climb([
        _set(12, 5),
        _set(12, 5),
        _set(12, 5),
      ], equipment: Equipment.bodyweight);

      expect(_shown(at0).first, (12, 0.0));
      expect(_shown(at5).first, (8, 7.5));
    });

    test('in pounds the step is 5 lb', () {
      final pound = 1 / weightIn(1, WeightUnit.lb);
      final last = List.filled(3, _set(12, 100 * pound));

      final kg = climb(last, unit: WeightUnit.lb).first.start.kg;

      expect(shownWeight(kg, WeightUnit.lb), 105);
    });

    test('dumbbells go to the next size of the gym', () {
      const gym = Dumbbells(low: 1, high: 4, heaviest: 50);
      final last = List.filled(3, _set(12, 14));

      final starts = climb(last, equipment: Equipment.dumbbell, dumbbells: gym);

      expect(starts.first.start.kg, 18);
    });
  });

  group('fixed', () {
    test('keeps the planned weight, reps of last time at that weight', () {
      final starts = _starts(_plan, [
        _set(11, 60),
        _set(10, 65),
        _set(9, 60),
      ], way: WeightWay.fixed);

      expect(_shown(starts), [(11, 60.0), (8, 60.0), (9, 60.0)]);
      expect(starts.map((set) => set.isPlanned), everyElement(isTrue));
    });

    test('without a planned weight it is that of last time', () {
      final starts = _starts(
        [_set(8, 0)],
        [_set(10, 40)],
        way: WeightWay.fixed,
      );

      expect(_shown(starts), [(10, 40.0)]);
    });

    test('nothing added to the body stays nothing', () {
      final starts = _starts(
        [_set(8, 0)],
        [_set(10, 5)],
        way: WeightWay.fixed,
        equipment: Equipment.bodyweight,
      );

      expect(_shown(starts), [(8, 0.0)]);
    });
  });

  group('last time', () {
    final history = [
      _past('other', 'pull', [_set(5, 90)]),
      _past('warm', 'push', [_set(5, 20, SetKind.warmUp)]),
      _past('same', 'push', [_set(8, 60)]),
      _past('old', 'push', [_set(8, 50)]),
    ];

    test('is the newest of the same plan with a normal set', () {
      expect(lastTime(history, 'bench', planId: 'push').single.kg, 60);
    });

    test('else the newest of any', () {
      expect(lastTime(history, 'bench', planId: 'legs').single.kg, 90);
      expect(lastTime(history, 'bench').single.kg, 90);
      expect(lastTime(history, 'squat'), isEmpty);
    });

    test('warm-ups alone count only without anything else', () {
      expect(lastTime([history[1]], 'bench').single.kind, SetKind.warmUp);
    });
  });

  group('next time', () {
    test('short texts take the next weight and keep the planned reps', () {
      final next = nextSetsOf([
        _past('a', 'push', List.filled(3, _set(12, 80))),
      ], WeightUnit.kg);

      final sets = next(
        'push',
        _bench(_plan, way: WeightWay.climbs, topReps: 12),
      );

      expect(
        [for (final set in sets) (set.reps, set.kg)],
        [(8, 82.5), (8, 82.5), (8, 82.5)],
      );
    });

    test('cardio stays as planned', () {
      const ride = SetEntry.cardio(seconds: 600, level: 5);
      final planned = _bench(const [ride], kind: ExerciseKind.cardio);

      final sets = nextSets(planned, last: const [], unit: WeightUnit.kg);

      expect(sets, planned.sets);
    });
  });
}
