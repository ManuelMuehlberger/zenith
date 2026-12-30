import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/calculations_lifetime.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/history.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/domain/periods.dart';
import 'package:zenith/domain/plan.dart';

ExerciseInfo _info(
  String id, {
  Muscle? main,
  List<Muscle> helpers = const [],
  ExerciseKind kind = ExerciseKind.strength,
}) => ExerciseInfo(
  id: id,
  name: id,
  kind: kind,
  equipment: Equipment.barbell,
  main: main,
  helpers: helpers,
);

final _bench = _info('bench', main: Muscle.chest, helpers: [Muscle.triceps]);
final _squat = _info('squat', main: Muscle.quads);
final _run = _info('run', kind: ExerciseKind.cardio);

PastWorkout _workout(
  DateTime start,
  List<ExerciseInfo> exercises, {
  int sets = 2,
  double kg = 50,
}) => PastWorkout(
  id: '$start',
  name: 'Workout',
  style: CoverStyle.mosaic,
  color: CoverColor.orange,
  startedAt: start,
  minutes: 40,
  exercises: [
    for (final exercise in exercises)
      PastExercise(
        id: exercise.id,
        exercise: exercise,
        sets: exercise.kind == ExerciseKind.cardio
            ? const [SetEntry.cardio(seconds: 600, level: 0)]
            : List.filled(sets, SetEntry.strength(reps: 10, kg: kg)),
      ),
  ],
);

final _today = DateTime(2026, 12, 22, 18);

LifetimeReport _report(List<PastWorkout> history) =>
    lifetimeReport(history, today: _today);

void main() {
  test('is empty without a workout up to today', () {
    final report = _report([
      _workout(DateTime(2027), [_bench]),
    ]);

    expect(report.first, isNull);
    expect(report.periods, isEmpty);
    expect(report.points, isEmpty);
    expect((report.workouts, report.kg, report.unit), (0, 0, null));
  });

  test('splits the weight like the sets, helpers half', () {
    final report = _report([
      // 2000 kg: squat 2 sets, bench 2 sets with 1 for the triceps.
      _workout(DateTime(2026, 12, 1, 8), [_bench, _squat]),
    ]);

    // Legs 2, back 0, chest 2, arms 1 of 5.
    expect(report.points.single.totals, [800, 800, 1600, 2000]);
    expect(report.kg, 2000);
    expect(report.weighted, isTrue);
  });

  test('adds up over the workouts, oldest first', () {
    final report = _report([
      _workout(DateTime(2026, 12, 20), [_squat]),
      _workout(DateTime(2026, 11, 2), [_squat]),
    ]);

    expect([for (final p in report.points) p.totals.last], [1000, 2000]);
    expect(report.first, DateTime(2026, 11, 2));
    expect(report.unit, PeriodUnit.month);
    expect(
      [for (final p in report.periods) (p.workouts, p.sets, p.kg)],
      [(1, 2, 1000), (1, 2, 1000)],
    );
  });

  test('counts workouts without any weight, cardio and unknown as core', () {
    final report = _report([
      _workout(DateTime(2026, 12, 1), [_squat], kg: 0),
      _workout(DateTime(2026, 12, 2), [_run]),
      _workout(DateTime(2026, 12, 3), [_info('grip')], kg: 0),
    ]);

    expect(report.weighted, isFalse);
    expect(report.points.last.totals, [1, 1, 1, 3]);
    expect(report.periods.single.pieces.map((p) => p.sets), [2, 0, 2]);
  });

  test('counts help on an assisted machine as sets, not as weight', () {
    final report = _report([
      _workout(DateTime(2026, 12, 1), [_info('assisted-pull-up')], kg: 20),
    ]);

    expect((report.kg, report.weighted), (0, false));
    expect(report.periods.single.pieces.single.sets, 2);
  });

  test('a piece is a workout, a week of them or a month', () {
    List<PastWorkout> since(DateTime first) => [
      _workout(first, [_squat]),
      _workout(DateTime(2026, 12, 7, 8), [_squat]),
      _workout(DateTime(2026, 12, 7, 19), [_squat]),
      _workout(DateTime(2026, 12, 8), [_squat]),
    ];
    List<int> pieces(DateTime first) => [
      for (final piece in _report(since(first)).periods.last.pieces) piece.sets,
    ];

    expect(pieces(DateTime(2026, 6, 1)), [2, 2, 2]);
    expect(pieces(DateTime(2022, 1, 3)), [6]);
    expect(pieces(DateTime(2012, 1, 3)), [6]);
    expect(_report(since(DateTime(2022, 1, 3))).unit, PeriodUnit.quarter);
    expect(_report(since(DateTime(2012, 1, 3))).unit, PeriodUnit.year);
  });

  test('keeps periods without a workout', () {
    final report = _report([
      _workout(DateTime(2026, 10, 5), [_squat]),
      _workout(DateTime(2026, 12, 5), [_squat]),
    ]);

    expect(report.periods.map((p) => p.workouts), [1, 0, 1]);
    expect(report.periods[1].pieces, isEmpty);
  });

  test('gives the weight of an exercise without a muscle to core', () {
    final own = _info('own');
    final report = _report([
      PastWorkout(
        id: 'w',
        name: 'Workout',
        style: CoverStyle.mosaic,
        color: CoverColor.orange,
        startedAt: DateTime(2026, 12, 1),
        minutes: 40,
        exercises: [
          PastExercise(
            id: 'a',
            exercise: _squat,
            sets: const [SetEntry.strength(reps: 10, kg: 100)],
          ),
          PastExercise(
            id: 'b',
            exercise: own,
            sets: const [
              SetEntry.strength(reps: 10, kg: 7),
              SetEntry.strength(reps: 10, kg: 7),
              SetEntry.strength(reps: 10, kg: 7),
            ],
          ),
        ],
      ),
    ]);

    expect(report.kg, 1210);
    // Legs keep their 1000 kg, the 210 kg are not shared like the sets.
    expect(report.points.single.totals, [1000, 1000, 1000, 1210]);
  });

  test('a warm-up is not among the weight lifted', () {
    final report = _report([
      PastWorkout(
        id: 'w',
        name: 'Workout',
        style: CoverStyle.mosaic,
        color: CoverColor.orange,
        startedAt: DateTime(2026, 12, 1),
        minutes: 30,
        exercises: [
          PastExercise(
            id: 'e',
            exercise: _bench,
            sets: [
              for (final kind in SetKind.values)
                SetEntry.strength(reps: 10, kg: 10, kind: kind),
            ],
          ),
        ],
      ),
    ]);

    expect(report.kg, 200);
  });
}
