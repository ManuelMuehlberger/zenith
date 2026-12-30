import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/calculations_strength.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/history.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/domain/plan.dart';

import '../helpers/sample_history.dart';

const _frames = {
  '7d': Timeframe.days7,
  '4w': Timeframe.weeks4,
  '6m': Timeframe.months6,
};

ExerciseInfo _info(String id, {Muscle? main = Muscle.chest}) => ExerciseInfo(
  id: id,
  name: id,
  kind: ExerciseKind.strength,
  equipment: Equipment.barbell,
  main: main,
);

PastWorkout _workout(
  int day,
  Map<ExerciseInfo, List<(int reps, double kg)>> exercises,
) => PastWorkout(
  id: '$day',
  name: 'Workout',
  style: CoverStyle.mosaic,
  color: CoverColor.orange,
  startedAt: DateTime(2026, 12, day, 18),
  minutes: 40,
  exercises: [
    for (final MapEntry(key: exercise, value: sets) in exercises.entries)
      PastExercise(
        id: '$day-${exercise.id}',
        exercise: exercise,
        sets: [
          for (final (reps, kg) in sets) SetEntry.strength(reps: reps, kg: kg),
        ],
      ),
  ],
);

void main() {
  final sample = SampleHistory.load();
  final expected = SampleHistory.expected();
  final today = sample.today;
  final bench = _info('bench');
  final squat = _info('squat', main: Muscle.quads);
  final pullUp = _info('pull-up', main: Muscle.back);

  StrengthReport report(
    Timeframe frame, {
    Muscle? muscle,
    List<PastWorkout>? history,
  }) => strengthReport(
    history ?? sample.workouts,
    today: today,
    frame: frame,
    muscle: muscle,
  );

  ExerciseReport exercise(
    String id, {
    Timeframe frame = Timeframe.weeks4,
    List<PastWorkout>? history,
    ExerciseInfo? info,
  }) => exerciseReport(
    history ?? sample.workouts,
    id,
    today: today,
    frame: frame,
    exercise: info,
  );

  test('the one-rep max adds a thirtieth of the weight per rep', () {
    expect(oneRepMax(const SetEntry.strength(reps: 6, kg: 50)), 60);
    expect(oneRepMax(const SetEntry.strength(reps: 6, kg: 0)), 0);
  });

  test('a single rep counts as its own weight', () {
    expect(oneRepMax(const SetEntry.strength(reps: 1, kg: 93)), 93);
    expect(oneRepMax(const SetEntry.strength(reps: 2, kg: 90)), 96);
    // So two reps with a little less now beat the single.
    expect(
      isBetterSet(
        const SetEntry.strength(reps: 2, kg: 90),
        const SetEntry.strength(reps: 1, kg: 93),
      ),
      isTrue,
    );
  });

  for (final MapEntry(key: name, value: frame) in _frames.entries) {
    group('the sample history over $name', () {
      final values = (expected['frames'] as Map)[name] as Map<String, dynamic>;
      final gains = values['strengthGainPercent'] as Map<String, dynamic>;

      test('has the expected gain per exercise', () {
        final strengths = {
          for (final e in report(frame).exercises) e.exercise.name: e,
        };

        expect(strengths, hasLength((values['exercises'] as List).length));
        for (final Map<String, dynamic> row in values['exercises']) {
          final strength = strengths[row['name']]!;
          expect(strength.fromKg, closeTo(row['from'] as num, 0.006));
          expect(strength.toKg, closeTo(row['to'] as num, 0.006));
          expect(
            strength.gainPercent,
            closeTo(row['gainPercent'] as num, 0.006),
          );
        }
      });

      test('has the expected gain together and per muscle', () {
        expect(report(frame).gainPercent, closeTo(gains['All'] as num, 0.006));
        for (final muscle in report(frame).musclesWithData) {
          final gain = report(frame, muscle: muscle).gainPercent!;
          expect(
            '+${gain.round()}%',
            (gains[muscle.label] as Map)['shown'],
            reason: muscle.label,
          );
        }
      });
    });
  }

  test('lists the largest gain first, equal ones as first trained', () {
    final names = report(
      Timeframe.weeks4,
    ).exercises.map((e) => e.exercise.name);

    expect(names, [
      'Face pull',
      'Hammer curl',
      'Barbell row',
      'Lateral raise',
      'Incline dumbbell',
      'Lat pulldown',
      'Front squat',
      'Leg press',
      'Calf raise',
      'Romanian deadlift',
      'Overhead press',
      'Bench press',
    ]);
    expect(
      report(Timeframe.days7).exercises.take(3).map((e) => e.exercise.name),
      [
        for (final Map<String, dynamic> row in expected['topGainInLast7Days'])
          row['name'],
      ],
    );
  });

  test('names the muscles with data, whatever the filter is', () {
    final quads = report(Timeframe.weeks4, muscle: Muscle.quads);

    expect(quads.exercises.map((e) => e.exercise.name), [
      'Front squat',
      'Leg press',
    ]);
    expect(quads.musclesWithData, {
      Muscle.chest,
      Muscle.back,
      Muscle.shoulders,
      Muscle.biceps,
      Muscle.quads,
      Muscle.hamstrings,
      Muscle.calves,
    });
  });

  test('an exercise done once has no gain and comes last', () {
    final history = [
      _workout(1, {
        bench: [(6, 50)],
      }),
      _workout(21, {
        squat: [(6, 80)],
        bench: [(6, 40)],
      }),
    ];

    final result = report(Timeframe.days7, history: history);

    expect(result.exercises.map((e) => e.exercise.id), ['bench', 'squat']);
    expect(result.exercises.first.gainPercent, closeTo(-20, 0.001));
    expect(result.exercises.last.gainPercent, isNull);
    expect(result.exercises.last.toKg, 96);
    expect(result.gainPercent, closeTo(-20 / 2, 0.001));
    expect(
      report(
        Timeframe.days7,
        history: history,
        muscle: Muscle.quads,
      ).gainPercent,
      isNull,
    );
  });

  test('the curves together keep the last value of each exercise, and a new '
      'one does not make the line jump', () {
    final history = [
      _workout(1, {
        bench: [(6, 50)],
      }),
      _workout(8, {
        bench: [(6, 60)],
      }),
      _workout(15, {
        squat: [(6, 80)],
      }),
    ];

    final together = report(Timeframe.days7, history: history).together;

    expect(together.map((p) => p.date.day), [1, 8, 15]);
    expect(together.map((p) => p.percent.round()), [0, 10, 10]);
  });

  test('each point knows the sets of its workout', () {
    final history = [
      _workout(1, {
        bench: [(6, 50), (6, 50)],
      }),
    ];

    final points = report(
      Timeframe.days7,
      history: history,
    ).exercises.single.points;

    expect(points.single.sets, 2);
  });

  test('sets without weight are left out of strength', () {
    final history = [
      _workout(1, {
        pullUp: [(8, 0), (7, 0)],
      }),
      _workout(8, {
        pullUp: [(10, 0)],
      }),
    ];

    final strength = report(Timeframe.days7, history: history);
    final own = exercise('pull-up', history: history);

    expect(strength.exercises, isEmpty);
    expect(strength.together, isEmpty);
    expect(strength.gainPercent, isNull);
    expect(strength.musclesWithData, isEmpty);
    expect(own.sessions.map((s) => s.best.reps), [8, 10]);
    expect(own.gainKg, isNull);
    expect(own.bestKg, isNull);
  });

  group('with a body weight', () {
    final weights = [
      BodyWeightEntry(date: DateTime(2026, 12, 14), kg: 70),
      BodyWeightEntry(date: DateTime(2026, 12, 5), kg: 80),
    ];
    final history = [
      _workout(1, {
        pullUp: [(6, 0)],
      }),
      _workout(8, {
        pullUp: [(3, 10), (12, 0)],
      }),
      _workout(21, {
        pullUp: [(6, 20)],
      }),
    ];

    test('pull-ups count it, also without added weight', () {
      final strength = strengthReport(
        history,
        today: today,
        frame: Timeframe.all,
        bodyWeights: weights,
      ).exercises.single;
      final own = exerciseReport(
        history,
        'pull-up',
        today: today,
        frame: Timeframe.all,
        bodyWeights: weights,
      );

      // Before the first entry that one counts, then the last one so far.
      expect(own.sessions.map((s) => s.bodyKg), [80, 80, 70]);
      expect(own.sessions.map((s) => s.oneRepMaxKg), [96, 112, 108]);
      // 12 times the body beat 3 times 10 kg more.
      expect(own.sessions[1].best.reps, 12);
      expect(own.gainKg, closeTo(12, 0.001));
      expect((own.bestKg, own.withBody), (20, true));
      expect((strength.fromKg, strength.toKg), (96, 108));
      expect(strength.gainPercent, closeTo(12.5, 0.001));
      expect(strength.withBody, isTrue);
    });

    test('less help on an assisted machine is more strength', () {
      final machine = _info('assisted-pull-up', main: Muscle.back);
      final own = exerciseReport(
        [
          _workout(6, {
            machine: [(6, 40)],
          }),
          _workout(8, {
            machine: [(6, 30), (6, 35)],
          }),
          _workout(9, {
            machine: [(6, 90)],
          }),
        ],
        'assisted-pull-up',
        today: today,
        frame: Timeframe.all,
        bodyWeights: weights,
      );

      expect(own.sessions.map((s) => s.oneRepMaxKg), [48, 60, 0]);
      expect(own.sessions[1].best.kg, 30);
      expect(own.sessions.first.bodyKg, 0);
      expect(own.gainKg, closeTo(12, 0.001));
    });

    test('other exercises do not', () {
      final result = exerciseReport(
        [
          _workout(8, {
            bench: [(6, 50)],
          }),
        ],
        'bench',
        today: today,
        frame: Timeframe.all,
        bodyWeights: weights,
      );

      expect(result.sessions.single.oneRepMaxKg, 60);
      expect((result.sessions.single.bodyKg, result.withBody), (0, false));
    });
  });

  test('one exercise has its sessions, gain and heaviest weight', () {
    final result = exercise('bench-press');

    expect(result.sessions, hasLength(17));
    expect(result.sessions.where((s) => s.inFrame), hasLength(3));
    expect(result.sessions.last.best.kg, 60);
    expect(result.sessions.last.oneRepMaxKg, 76);
    expect(result.gainKg, closeTo(76 - 70.92, 0.006));
    expect(result.bestKg, 60);
  });

  test('the best set counts, also with the exercise twice in a workout', () {
    final history = [
      PastWorkout(
        id: 'w',
        name: 'Workout',
        style: CoverStyle.mosaic,
        color: CoverColor.orange,
        startedAt: DateTime(2026, 12, 21),
        minutes: 30,
        exercises: [
          for (final (reps, kg) in [(12, 40.0), (3, 55.0)])
            PastExercise(
              id: '$kg',
              exercise: bench,
              sets: [SetEntry.strength(reps: reps, kg: kg)],
            ),
        ],
      ),
    ];

    final session = exercise('bench', history: history).sessions.single;

    expect(session.sets, hasLength(2));
    expect(session.best.kg, 55);
  });

  test('a never done exercise needs its description', () {
    expect(exercise('bench', history: [], info: bench).sessions, isEmpty);
    expect(() => exercise('bench', history: []), throwsArgumentError);
  });

  test('All compares with the very first value', () {
    final history = [
      _workout(1, {
        bench: [(6, 50)],
      }),
      _workout(8, {
        bench: [(6, 55)],
      }),
      _workout(21, {
        bench: [(6, 60)],
      }),
    ];

    final result = report(Timeframe.all, history: history);

    expect(result.gainPercent, closeTo(20, 0.001));
    expect(result.exercises.single.fromKg, 60);
    expect(result.exercises.single.toKg, 72);
    final one = exerciseReport(
      history,
      'bench',
      today: today,
      frame: Timeframe.all,
    );
    expect(one.gainKg, closeTo(12, 0.001));
    expect(one.sessions.every((s) => s.inFrame), isTrue);
  });

  test('a set is better by one-rep max, then reps, then time', () {
    const heavy = SetEntry.strength(reps: 1, kg: 100);
    const many = SetEntry.strength(reps: 20, kg: 80);

    expect(isBetterSet(many, heavy), isTrue);
    expect(isBetterSet(heavy, many), isFalse);
    expect(
      isBetterSet(
        const SetEntry.cardio(seconds: 20, level: 0),
        const SetEntry.cardio(seconds: 10, level: 0),
      ),
      isTrue,
    );
  });

  test('names when any workout was done, oldest first', () {
    final bench = _info('bench');
    final report = strengthReport(
      [
        _workout(20, {
          bench: [(8, 60)],
        }),
        _workout(2, {}),
      ],
      today: DateTime(2026, 12, 22),
      frame: Timeframe.weeks4,
    );

    expect([for (final day in report.trained) day.day], [2, 20]);
  });
}
