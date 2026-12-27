import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/calculations_strength.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/history.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/strength_rings.dart';

final _today = DateTime(2026, 12, 27);

ExerciseInfo _info(String id, [Muscle main = Muscle.chest]) => ExerciseInfo(
  id: id,
  name: id,
  kind: ExerciseKind.strength,
  equipment: Equipment.barbell,
  main: main,
);

final _bench = _info('bench');
final _fly = _info('fly');
final _squat = _info('squat', Muscle.quads);

/// A workout [ago] days before [today] with one set of an estimate of [kg]:
/// 30 reps with half of it.
PastWorkout _done(
  ExerciseInfo exercise,
  int ago,
  double kg, {
  DateTime? today,
  int hour = 18,
  int minute = 0,
}) {
  final day = today ?? _today;
  return PastWorkout(
    id: '${exercise.id}-$ago-$kg-$hour',
    name: 'Workout',
    style: CoverStyle.mosaic,
    color: CoverColor.orange,
    startedAt: DateTime(day.year, day.month, day.day - ago, hour, minute),
    minutes: 40,
    exercises: [
      PastExercise(
        id: '${exercise.id}-$ago',
        exercise: exercise,
        sets: [SetEntry.strength(reps: 30, kg: kg / 2)],
      ),
    ],
  );
}

StrengthRings _rings(
  List<PastWorkout> history, {
  DateTime? today,
  List<NewBest> newBests = const [],
  List<GoldMoment> gold = const [],
}) => strengthRings(
  strengthReport(history, today: today ?? _today, frame: Timeframe.all),
  today: today ?? _today,
  newBests: newBests,
  gold: gold,
);

RingMuscle _of(StrengthRings rings, Muscle muscle) =>
    rings.muscles[muscle.index];

NewBest _best(ExerciseInfo exercise, int ago) => NewBest(
  exercise: exercise,
  kg: 100,
  previousKg: 90,
  date: DateTime(2026, 12, 27 - ago, 18),
  count: 1,
);

GoldMoment _jump(ExerciseInfo exercise, int ago) => GoldMoment(
  kind: GoldKind.greatJump,
  day: DateTime(2026, 12, 27 - ago),
  exercise: exercise,
);

void main() {
  test('without any training there is nothing to show', () {
    final rings = _rings(const []);

    expect(rings.muscles.map((m) => m.muscle), Muscle.values);
    expect(rings.muscles.any((muscle) => muscle.trained), isFalse);
    expect(rings.muscles.every((m) => m.now == 1 && m.past.isEmpty), isTrue);
    expect(rings.exercises, isEmpty);
    expect(rings.isFirst, isFalse);
    expect(rings.gainPercent(), isNull);
  });

  test('the week is today and the 6 days before', () {
    final rings = _rings([_done(_bench, 7, 100), _done(_bench, 6, 110)]);

    expect(rings.exercises.single.toKg, closeTo(110, 1e-9));
    expect(rings.exercises.single.fromKg, closeTo(100, 1e-9));
    expect(rings.exercises.single.gainPercent, closeTo(10, 1e-9));
    expect(_rings([_done(_bench, 7, 100)]).exercises, isEmpty);
  });

  test('the average is of the best of each of the 8 weeks', () {
    final rings = _rings([
      _done(_bench, 63, 50),
      _done(_bench, 62, 90),
      // One block: a light day counts for nothing.
      _done(_bench, 13, 60),
      _done(_bench, 8, 110),
      // A light day beside a heavy one of the week.
      _done(_bench, 5, 120),
      _done(_bench, 1, 70),
    ]);

    expect(rings.exercises.single.fromKg, closeTo(100, 1e-9));
    expect(rings.exercises.single.toKg, closeTo(120, 1e-9));
    expect(_of(rings, Muscle.chest).now, closeTo(1.2, 1e-9));
  });

  test('after a long break the last value before counts', () {
    final rings = _rings([
      _done(_bench, 200, 120),
      _done(_bench, 63, 80),
      _done(_bench, 0, 100),
    ]);

    expect(rings.exercises.single.fromKg, closeTo(80, 1e-9));
    expect(rings.exercises.single.gainPercent, closeTo(25, 1e-9));
    expect(rings.isFirst, isFalse);
  });

  test('a first time is listed last and is no part of an average', () {
    final rings = _rings([
      _done(_bench, 10, 100),
      _done(_fly, 1, 40),
      _done(_bench, 1, 90),
    ]);

    expect(rings.exercises.map((e) => e.exercise.id), ['bench', 'fly']);
    expect(rings.exercises.last.fromKg, isNull);
    expect(rings.exercises.last.gainPercent, isNull);
    expect(rings.gainPercent(), closeTo(-10, 1e-9));
    expect(_of(rings, Muscle.chest).now, closeTo(.9, 1e-9));
    expect(rings.isFirst, isFalse);
  });

  test('in the first week nothing is compared', () {
    final rings = _rings([_done(_bench, 6, 100), _done(_bench, 0, 120)]);

    expect(rings.isFirst, isTrue);
    expect(rings.gainPercent(), isNull);
    expect(_of(rings, Muscle.chest).now, 1);
    expect(_of(rings, Muscle.chest).past, isEmpty);
    expect(_of(rings, Muscle.chest).dot, RingDot.trained);
  });

  test('equal gains keep one order', () {
    final history = [
      for (final exercise in [_bench, _fly, _squat]) ...[
        _done(exercise, 10, 100),
        _done(exercise, 1, 110),
      ],
    ];
    List<String> order() => [
      for (final e in _rings(history).exercises) e.exercise.id,
    ];

    expect(order(), ['bench', 'fly', 'squat']);
    expect(order(), order());
  });

  test('a muscle not trained keeps its earlier rings', () {
    final rings = _rings([
      _done(_squat, 120, 50),
      _done(_squat, 20, 100),
      _done(_bench, 1, 100),
    ]);
    final quads = _of(rings, Muscle.quads);

    expect(quads.dot, RingDot.notTrained);
    expect(quads.now, 1);
    expect(quads.past, [closeTo(.5, 1e-9), closeTo(.5, 1e-9)]);
    // Only new in the week, so it goes with the others.
    expect(_of(rings, Muscle.chest).past, quads.past);
    expect(rings.muscles.map((m) => m.past.length).toSet(), {2});
  });

  test('there is a ring for each 4 full weeks before the 8 weeks', () {
    int rings(int oldest) => _of(
      _rings([_done(_bench, oldest, 100), _done(_bench, 0, 100)]),
      Muscle.chest,
    ).past.length;

    expect(rings(62), 0);
    expect(rings(89), 0);
    expect(rings(90), 1);
    expect(rings(118), 2);
    expect(rings(1000), 6);
  });

  test('the rings are spread evenly over a long history, oldest first', () {
    // 6 parts of 40 days, ending 263, 223, 183, 143, 103 and 63 days ago.
    final rings = _rings([
      for (final (i, ago) in [302, 263, 223, 183, 143, 103, 63].indexed)
        _done(_bench, ago, 40.0 + 10 * i),
      _done(_bench, 10, 100),
    ]);

    expect(_of(rings, Muscle.chest).past, [
      for (final share in [.5, .6, .7, .8, .9, 1.0]) closeTo(share, 1e-9),
    ]);
  });

  test('a muscle averages its exercises, a later one with its first value', () {
    final rings = _rings([
      _done(_bench, 118, 50),
      _done(_fly, 20, 30),
      _done(_bench, 10, 100),
    ]);

    // Bench 50 of 100, fly its first value of its own 30.
    expect(_of(rings, Muscle.chest).past, [
      closeTo(.75, 1e-9),
      closeTo(.75, 1e-9),
    ]);
  });

  test('a muscle without data goes with the others in the earlier rings', () {
    final rings = _rings([
      _done(_bench, 118, 50),
      _done(_bench, 10, 100),
      _done(_squat, 118, 70),
      _done(_squat, 10, 100),
    ]);

    // Chest was at half of it, quads at 70%.
    expect(_of(rings, Muscle.core).past.first, closeTo(.6, 1e-9));
    expect(_of(rings, Muscle.core).now, 1);
    expect(_of(rings, Muscle.chest).past.first, closeTo(.5, 1e-9));
  });

  test('the dot says the most that happened in the week', () {
    final history = [
      for (final exercise in [_bench, _fly, _squat]) _done(exercise, 1, 100),
    ];
    RingDot chest(List<NewBest> bests, List<GoldMoment> gold) =>
        _of(_rings(history, newBests: bests, gold: gold), Muscle.chest).dot;

    expect(chest(const [], const []), RingDot.trained);
    expect(chest([_best(_fly, 6)], const []), RingDot.newBest);
    expect(chest([_best(_fly, 7)], const []), RingDot.trained);
    expect(chest([_best(_bench, 1)], [_jump(_fly, 1)]), RingDot.greatJump);
    expect(chest(const [], [_jump(_fly, 7)]), RingDot.trained);
    expect(_of(_rings(history), Muscle.back).dot, RingDot.notTrained);
  });

  test('a muscle trained without weight counts as trained', () {
    final rings = strengthRings(
      strengthReport(
        [_done(_bench, 1, 100)],
        today: _today,
        frame: Timeframe.all,
      ),
      today: _today,
      newBests: [_best(_bench, 1)],
      gold: const [],
      trained: const [Muscle.core, Muscle.chest],
    );

    expect(_of(rings, Muscle.core).dot, RingDot.trained);
    expect(_of(rings, Muscle.core).now, 1);
    expect(rings.gainPercent(Muscle.core), isNull);
    expect(_of(rings, Muscle.chest).dot, RingDot.newBest);
  });

  test('there is at most one great jump, the latest', () {
    final rings = _rings(
      [_done(_bench, 5, 100), _done(_squat, 1, 100)],
      gold: [_jump(_squat, 1), _jump(_bench, 5)],
    );

    expect(_of(rings, Muscle.quads).dot, RingDot.greatJump);
    expect(_of(rings, Muscle.chest).dot, RingDot.trained);
  });

  test('a change of the clock shifts no day', () {
    // After the last Sundays of March and of October 2027.
    for (final today in [DateTime(2027, 3, 31), DateTime(2027, 11, 3)]) {
      final rings = _rings([
        _done(_bench, 7, 100, today: today, hour: 23, minute: 30),
        _done(_bench, 6, 110, today: today, hour: 0, minute: 30),
      ], today: today);

      expect(rings.exercises.single.toKg, closeTo(110, 1e-9));
      expect(rings.exercises.single.fromKg, closeTo(100, 1e-9));
    }
  });

  test('the sample data gives plausible rings', () {
    final stores = SampleStores();
    final insights = stores.insights;
    final today = DateTime(2026, 12, 22);
    final rings = strengthRings(
      insights.strength(Timeframe.all),
      today: today,
      newBests: insights.achievements().newBests,
      gold: insights.goldMoments(),
    );
    printOnFailure(
      'gain ${rings.gainPercent()}, '
      '${rings.muscles.first.past.length} rings, '
      '${[
        for (final m in rings.muscles) '${m.muscle.name} ${m.dot.name} '
              '${m.now.toStringAsFixed(3)} '
              '${[for (final v in m.past) v.toStringAsFixed(2)]}',
      ]}',
    );

    expect(rings.exercises, isNotEmpty);
    expect(rings.isFirst, isFalse);
    expect(rings.gainPercent()!.abs(), lessThan(30));
    for (final muscle in rings.muscles) {
      expect(muscle.past, hasLength(rings.muscles.first.past.length));
      for (final share in [muscle.now, ...muscle.past]) {
        expect(share, inInclusiveRange(.3, 1.7));
      }
    }
    expect(
      rings.muscles.where((m) => m.dot == RingDot.greatJump).length,
      lessThan(2),
    );
  });
}
