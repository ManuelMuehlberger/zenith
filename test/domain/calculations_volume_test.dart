import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/calculations_volume.dart';
import 'package:zenith/domain/calendar.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/history.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/domain/periods.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/wording.dart';

import '../helpers/sample_history.dart';

const _frames = {
  '7d': Timeframe.days7,
  '4w': Timeframe.weeks4,
  '6m': Timeframe.months6,
};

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

PastWorkout _workout(
  DateTime start,
  ExerciseInfo exercise, {
  int sets = 3,
  double kg = 50,
}) => PastWorkout(
  id: '$start',
  name: 'Workout',
  style: CoverStyle.mosaic,
  color: CoverColor.orange,
  startedAt: start,
  minutes: 40,
  exercises: [
    PastExercise(
      id: 'e',
      exercise: exercise,
      sets: List.filled(sets, SetEntry.strength(reps: 10, kg: kg)),
    ),
  ],
);

void main() {
  final sample = SampleHistory.load();
  final expected = SampleHistory.expected();
  final today = sample.today;
  final bench = _info('bench', main: Muscle.chest, helpers: [Muscle.triceps]);

  VolumeReport report(
    Timeframe frame, {
    VolumeUnit unit = VolumeUnit.reps,
    Muscle? muscle,
    MusclePart? part,
    int? block,
    List<PastWorkout>? history,
    DateTime? on,
  }) => volumeReport(
    history ?? sample.workouts,
    today: on ?? today,
    frame: frame,
    unit: unit,
    muscle: muscle,
    part: part,
    block: block,
  );

  VolumeAmount amountOf(VolumeReport report, String name) => name == 'All'
      ? report.total
      : report.byMuscle[Muscle.values.firstWhere((m) => m.label == name)]!;

  test('counts the reps of an assisted machine, but no kg', () {
    final history = [
      _workout(today, _info('assisted-pull-up', main: Muscle.back), kg: 20),
    ];
    VolumeReport read(VolumeUnit unit) =>
        report(Timeframe.days7, unit: unit, history: history);

    expect(read(VolumeUnit.reps).total.value, 30);
    expect(read(VolumeUnit.kg).total.value, 0);
    expect(read(VolumeUnit.reps).exercises.single.kg, 0);
  });

  for (final MapEntry(key: name, value: frame) in _frames.entries) {
    final values = expected['frames'][name] as Map<String, dynamic>;
    for (final (unit, amountKey, usualKey) in [
      (VolumeUnit.reps, 'volumeReps', 'usualReps'),
      (VolumeUnit.kg, 'volumeKg', 'usualKg'),
    ]) {
      test('amounts and usual of $name in ${unit.name} match the sample', () {
        final volume = report(frame, unit: unit);
        final usual = values[usualKey] as Map<String, dynamic>?;
        for (final entry in (values[amountKey] as Map).entries) {
          final amount = amountOf(volume, entry.key as String);
          expect(amount.value, closeTo(entry.value as num, 0.006));
          expect(
            amount.usual == null
                ? null
                : [amount.usual!.low, amount.usual!.high],
            usual?[entry.key],
            reason: entry.key as String,
          );
        }
      });
    }

    test('words of $name match the sample', () {
      final volume = report(frame);
      final words = values['word'] as Map<String, dynamic>?;
      if (words == null) {
        expect(volume.total.verdict, UsualVerdict.noComparison);
        return;
      }
      for (final entry in words.entries) {
        final verdict = amountOf(volume, entry.key).verdict;
        expect(verdictText(verdict), entry.value, reason: entry.key);
      }
      expect([
        for (final muscle in Muscle.values)
          if (volume.byMuscle[muscle]!.verdict == UsualVerdict.less)
            muscle.label,
      ], values['belowUsual']);
    });
  }

  test('the 18 weekly blocks match the sample', () {
    final weekly = expected['weeklyBlocks'] as Map<String, dynamic>;
    final reps = report(Timeframe.weeks4).blocks;
    final kg = report(Timeframe.weeks4, unit: VolumeUnit.kg).blocks;

    expect(reps.map((b) => b.value), weekly['reps']);
    // The file rounds to whole kilograms.
    expect(kg.map((b) => b.value.round()), weekly['kg']);
    expect(reps.where((b) => b.inFrame), reps.sublist(14));
    expect(reps.first.from, DateTime(2026, 8, 19));
    expect(reps.first.to, DateTime(2026, 8, 25));
    expect(reps.last.from, DateTime(2026, 12, 16));
    expect(reps.last.to, today);
  });

  test('has the blocks of every muscle, from the first trained one', () {
    final volume = report(Timeframe.months6);

    expect(volume.muscleBlocks.keys, Muscle.values);
    expect(volume.muscleBlocks[Muscle.back], hasLength(26));
    expect(
      volume.muscleBlocks[Muscle.back],
      report(Timeframe.months6, muscle: Muscle.back).blocks.map((b) => b.value),
    );
    expect(volume.firstBar, 8);
  });

  test('has the periods of All for every muscle, in amounts a week', () {
    final volume = report(Timeframe.all);

    expect(volume.muscleBlocks[Muscle.back], hasLength(5));
    expect(
      volume.muscleBlocks[Muscle.back],
      report(Timeframe.all, muscle: Muscle.back).blocks.map((b) => b.value),
    );
    expect(volume.firstBar, 0);
  });

  test('keeps at least 18 bars after a short history', () {
    final volume = volumeReport(
      const [],
      today: today,
      frame: Timeframe.months6,
      unit: VolumeUnit.reps,
    );

    expect(volume.firstBar, 8);
  });

  test('a muscle filters the total, the chart and the exercises', () {
    final volume = report(Timeframe.days7, muscle: Muscle.back);

    expect(volume.muscle, Muscle.back);
    expect(volume.total.value, 106.5);
    expect(volume.blocks.last.value, 106.5);
    expect(volume.byMuscle.length, Muscle.values.length);
    expect(volume.byMuscle[Muscle.chest]!.value, 62);
    expect(volume.exercises.map((e) => (e.exercise.name, e.reps, e.helps)), [
      ('Lat pulldown', 40, false),
      ('Barbell row', 32, false),
      ('Face pull', 45, true),
      ('Romanian deadlift', 24, true),
    ]);
  });

  test('exercises are averaged per week, most reps first', () {
    final exercises = report(Timeframe.weeks4).exercises;

    expect(exercises.take(6).map((e) => e.exercise.name), [
      'Face pull',
      'Lat pulldown',
      'Calf raise',
      'Barbell row',
      'Hammer curl',
      'Bench press',
    ]);
    expect(exercises[1].kg.round(), 1798);
    expect(exercises.map((e) => e.helps), everyElement(isFalse));
  });

  test('6 months are 26 blocks, 182 days, also in the graph', () {
    final volume = report(
      Timeframe.months6,
      history: [
        _workout(daysBefore(today, 181), bench),
        _workout(daysBefore(today, 182), _info('old', main: Muscle.back)),
      ],
    );

    expect(volume.blocks, hasLength(26));
    expect(volume.blocks.every((b) => b.inFrame), isTrue);
    expect(volume.blocks.first.from, daysBefore(today, 181));
    expect(volume.blocks.first.value, 30);
    expect(volume.exercises.map((e) => e.exercise.id), ['bench']);
  });

  test('weeks before the first workout do not lower the average', () {
    VolumeReport since(int days, Timeframe frame) => report(
      frame,
      history: [
        _workout(daysBefore(today, days), bench, sets: 13),
        _workout(today, bench, sets: 13),
      ],
    );

    // One, two and all blocks of the timeframe.
    expect(since(6, Timeframe.months6).total.value, 260);
    expect(since(7, Timeframe.months6).total.value, 130);
    expect(since(7, Timeframe.months6).exercises.single.reps, 130);
    expect(since(7, Timeframe.weeks4).total.value, 130);
    expect(since(181, Timeframe.months6).total.value, 10);
    // A break does count.
    expect(since(182, Timeframe.months6).total.value, 5);
  });

  test('a picked block of 6 months compares with blocks before the graph', () {
    final volume = report(
      Timeframe.months6,
      block: 0,
      history: [
        for (var week = 25; week < 30; week++)
          _workout(daysBefore(today, week * 7), bench),
      ],
    );

    expect(volume.total.usual, isNotNull);
  });

  test('a single block compares with the four blocks before it', () {
    final volume = report(Timeframe.months6, block: 24);

    expect(volume.total.value, 255);
    // 285, 221, 294 and 171 reps before it, the newest of them first.
    expect([volume.total.usual!.low, volume.total.usual!.high], [210, 280]);
    expect(volume.total.verdict, UsualVerdict.usual);
    expect(volume.blocks.where((b) => b.inFrame), [volume.blocks[24]]);
    expect(volume.exercises.fold<double>(0, (sum, e) => sum + e.reps), 255);
  });

  test('blocks without four weeks of history before them do not compare', () {
    expect(report(Timeframe.days7, block: 4).total.usual, isNotNull);
    final early = report(Timeframe.days7, block: 3).total;

    expect(early.usual, isNull);
    expect(early.verdict, UsualVerdict.noComparison);
  });

  test('in lb the usual range ends at round lb', () {
    final usual = volumeReport(
      sample.workouts,
      today: today,
      frame: Timeframe.days7,
      unit: VolumeUnit.kg,
      weightUnit: WeightUnit.lb,
    ).total.usual!;
    for (final end in [usual.low, usual.high]) {
      final hundreds = weightIn(end, WeightUnit.lb) / 100;
      expect(hundreds, closeTo(hundreds.roundToDouble(), 1e-6));
    }
  });

  test('an empty history has nothing to compare', () {
    final volume = report(Timeframe.days7, history: []);

    expect(volume.total.value, 0);
    expect(volume.total.verdict, UsualVerdict.noComparison);
    expect(volume.blocks, hasLength(18));
    expect(volume.exercises, isEmpty);
  });

  test('the first week has an amount but no comparison', () {
    final volume = report(Timeframe.days7, history: [_workout(today, bench)]);

    expect(volume.total.value, 30);
    expect(volume.total.verdict, UsualVerdict.noComparison);
    expect(
      verdictText(volume.total.verdict, trained: volume.total.value > 0),
      'No comparison yet',
    );
  });

  test('a muscle without usual and without sets was not trained lately', () {
    final calves = report(
      Timeframe.days7,
      history: [_workout(today, bench)],
    ).byMuscle[Muscle.calves]!;

    expect(calves.value, 0);
    expect(calves.verdict, UsualVerdict.noComparison);
  });

  test('a pause after regular training is less than usual', () {
    final volume = report(
      Timeframe.days7,
      history: [
        for (var week = 1; week <= 4; week++)
          _workout(DateTime(2026, 12, 22 - week * 7), bench),
      ],
    );

    expect(volume.total.verdict, UsualVerdict.less);
    // At least ten reps either way.
    expect([volume.total.usual!.low, volume.total.usual!.high], [20, 40]);
  });

  test('cardio never counts', () {
    final run = _info('run', kind: ExerciseKind.cardio);
    final volume = report(Timeframe.days7, history: [_workout(today, run)]);

    expect(volume.total.value, 0);
    expect(volume.exercises, isEmpty);
  });

  test('an exercise without a muscle counts for all muscles only', () {
    final volume = report(
      Timeframe.days7,
      history: [_workout(today, _info('carry'))],
    );

    expect(volume.total.value, 30);
    expect(volume.exercises.single.reps, 30);
    expect(volume.byMuscle.values.map((a) => a.value), everyElement(0));
  });

  test('a helper in the group of the main muscle adds nothing', () {
    final row = _info(
      'row',
      main: Muscle.back,
      helpers: [Muscle.back, Muscle.biceps, Muscle.biceps],
    );
    final volume = report(
      Timeframe.days7,
      history: [_workout(today, row)],
      muscle: Muscle.back,
    );

    expect(volume.total.value, 30);
    expect(volume.byMuscle[Muscle.biceps]!.value, 15);
    expect(volume.exercises.single.helps, isFalse);
  });

  test('blocks change at midnight, whatever the time of today', () {
    final volume = report(
      Timeframe.days7,
      on: DateTime(2026, 12, 22, 0, 1),
      history: [
        _workout(DateTime(2026, 12, 15, 23, 59), bench, sets: 1),
        _workout(DateTime(2026, 12, 16, 0, 1), bench, sets: 2),
        _workout(DateTime(2026, 12, 22, 23, 59), bench, sets: 4),
        _workout(DateTime(2026, 12, 23, 0, 1), bench, sets: 8),
      ],
    );

    expect(volume.total.value, 60);
    expect(volume.blocks[16].value, 10);
  });

  test('a change to summer time does not move a block', () {
    // The clocks in Europe go forward on 29 March 2026.
    final volume = report(
      Timeframe.days7,
      on: DateTime(2026, 4, 1),
      history: [
        _workout(DateTime(2026, 3, 25, 23, 30), bench, sets: 1),
        _workout(DateTime(2026, 3, 26, 0, 30), bench, sets: 2),
      ],
    );

    expect(volume.total.value, 20);
    expect(volume.blocks[16].value, 10);
    expect(volume.blocks.last.from, DateTime(2026, 3, 26));
    expect(volume.blocks[16].to, DateTime(2026, 3, 25));
  });

  group('All', () {
    // 12 October to 22 December are 72 days.
    final history = [
      _workout(DateTime(2026, 10, 12, 8), bench, sets: 6),
      _workout(DateTime(2026, 12, 21, 8), bench),
      _workout(DateTime(2027, 3, 1, 8), bench),
    ];
    final on = DateTime(2026, 12, 22);

    test('divides by the real weeks since the first workout', () {
      final all = report(Timeframe.all, history: history, on: on);

      expect(all.period, PeriodUnit.month);
      expect(all.total.value, closeTo(90 / (72 / 7), 1e-9));
      expect(all.total.usual, isNull);
      expect(all.total.verdict, UsualVerdict.noComparison);
      expect(all.byMuscle[Muscle.triceps]!.value, closeTo(45 / (72 / 7), 1e-9));
      expect(all.exercises.single.reps, closeTo(90 / (72 / 7), 1e-9));
      expect(all.exercises.single.kg, closeTo(4500 / (72 / 7), 1e-9));
    });

    test('has a block for each period with its amount a week', () {
      final all = report(Timeframe.all, history: history, on: on);

      expect(
        [for (final b in all.blocks) (b.from, b.to, b.inFrame)],
        [
          (DateTime(2026, 10, 12), DateTime(2026, 10, 31), true),
          (DateTime(2026, 11), DateTime(2026, 11, 30), true),
          (DateTime(2026, 12), DateTime(2026, 12, 22), true),
        ],
      );
      expect(all.blocks[0].value, closeTo(60 / (20 / 7), 1e-9));
      expect(all.blocks[1].value, 0);
      expect(all.blocks[2].value, closeTo(30 / (22 / 7), 1e-9));
    });

    test('a chosen period is averaged on its own', () {
      VolumeReport at(int block) =>
          report(Timeframe.all, history: history, on: on, block: block);

      expect(at(0).total.value, closeTo(60 / (20 / 7), 1e-9));
      expect(at(0).blocks.where((b) => b.inFrame), hasLength(1));
      expect(at(1).total.value, 0);
      expect(at(1).exercises, isEmpty);
      // Past the last one means the last one.
      expect(at(9).total.value, at(2).total.value);
    });

    test('is empty without a history', () {
      final all = report(Timeframe.all, history: const [], block: 2);

      expect(all.period, isNull);
      expect(all.blocks, isEmpty);
      expect(all.total.value, 0);
    });

    test('one workout counts as a week', () {
      final all = report(
        Timeframe.all,
        history: [history.first],
        on: DateTime(2026, 10, 12),
      );

      expect(all.total.value, 60);
    });
  });

  test('a warm-up is no volume, a wind-down is', () {
    final history = [
      PastWorkout(
        id: 'w',
        name: 'Workout',
        style: CoverStyle.mosaic,
        color: CoverColor.orange,
        startedAt: today,
        minutes: 30,
        exercises: [
          PastExercise(
            id: 'e',
            exercise: bench,
            sets: [
              for (final kind in SetKind.values)
                SetEntry.strength(reps: 10, kg: 10, kind: kind),
            ],
          ),
        ],
      ),
    ];

    double total(VolumeUnit unit) =>
        report(Timeframe.days7, history: history, unit: unit).total.value;

    expect((total(VolumeUnit.reps), total(VolumeUnit.kg)), (20, 200));
  });

  group('parts', () {
    ExerciseInfo back(String id, MusclePart? part) => ExerciseInfo(
      id: id,
      name: id,
      kind: ExerciseKind.strength,
      equipment: Equipment.cable,
      main: Muscle.back,
      parts: {Muscle.back: ?part},
    );
    final pulldown = back('pulldown', MusclePart.lats);
    final row = back('row', MusclePart.middleBack);
    const deadlift = ExerciseInfo(
      id: 'deadlift',
      name: 'deadlift',
      kind: ExerciseKind.strength,
      equipment: Equipment.barbell,
      main: Muscle.hamstrings,
      helpers: [Muscle.back],
      parts: {Muscle.back: MusclePart.lowerBack},
    );
    DateTime ago(int days) => DateTime(2026, 12, 22 - days, 9);
    final history = [
      _workout(ago(0), pulldown),
      _workout(ago(1), row, sets: 2),
      _workout(ago(2), deadlift, sets: 4),
      _workout(ago(3), back('own', null), sets: 1),
    ];
    final now = DateTime(2026, 12, 22, 18);

    VolumeReport of({MusclePart? part}) => report(
      Timeframe.days7,
      muscle: part?.muscle,
      part: part,
      history: history,
      on: now,
    );

    test('each rep counts for one part, so they add up to the muscle', () {
      final all = of();

      expect(all.byPart, hasLength(MusclePart.values.length));
      expect(all.byPart[MusclePart.lats]!.value, 30);
      expect(all.byPart[MusclePart.middleBack]!.value, 20);
      // Helping counts half, for the part too.
      expect(all.byPart[MusclePart.lowerBack]!.value, 20);
      expect(all.byPart[MusclePart.traps]!.value, 0);
      expect(all.ownByMuscle.keys, [Muscle.back]);
      expect(all.ownByMuscle[Muscle.back]!.value, 10);
      expect(all.byMuscle[Muscle.back]!.value, 30 + 20 + 20 + 10);
      expect(all.partBlocks[MusclePart.lats]!.last, 30);
      expect(all.ownBlocks[Muscle.back]!.last, 10);
    });

    test('a chosen part filters total, blocks and exercises', () {
      final lower = of(part: MusclePart.lowerBack);

      expect(lower.part, MusclePart.lowerBack);
      expect(lower.total.value, 20);
      expect(lower.blocks.last.value, 20);
      expect(
        [for (final e in lower.exercises) (e.exercise.id, e.helps)],
        [('deadlift', true)],
      );
      expect(of(part: MusclePart.traps).exercises, isEmpty);
    });

    test('no own exercises, no row for them', () {
      final none = report(
        Timeframe.months6,
        history: [_workout(ago(0), pulldown)],
        on: now,
      );

      expect(none.ownByMuscle, isEmpty);
      expect(none.ownBlocks, isEmpty);
    });
  });
}
