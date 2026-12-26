import 'package:zenith/domain/calculations_records.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/calculations_strength.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/history.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/wording.dart';

import '../helpers/sample_history.dart';

ExerciseInfo _info(String id, {ExerciseKind kind = ExerciseKind.strength}) =>
    ExerciseInfo(
      id: id,
      name: id,
      kind: kind,
      equipment: Equipment.barbell,
      main: Muscle.chest,
    );

/// [exercises] by id, each with its sets.
PastWorkout _workout(
  DateTime start,
  Map<ExerciseInfo, List<SetEntry>> exercises, {
  String? plan = 'push',
}) => PastWorkout(
  id: '$start',
  planId: plan,
  name: 'Workout',
  style: CoverStyle.mosaic,
  color: CoverColor.orange,
  startedAt: start,
  minutes: 40,
  exercises: [
    for (final MapEntry(key: exercise, value: sets) in exercises.entries)
      PastExercise(id: exercise.id, exercise: exercise, sets: sets),
  ],
);

List<SetEntry> _sets(double kg, List<int> reps) => [
  for (final count in reps) SetEntry.strength(reps: count, kg: kg),
];

/// The workouts of the picture `finish`: today, and the values of the running
/// workout as the last time (16 December).
(List<PastWorkout>, PastWorkout) _finish(SampleHistory sample) {
  final names = sample.exercises;
  final last = [
    ('Bench press', 60.0, [8, 8, 7, 7]),
    ('Overhead press', 40.0, [8, 7, 6]),
    ('Incline dumbbell', 22.0, [10, 9, 9]),
    ('Lateral raise', 10.0, [12, 12, 10]),
  ];
  final now = [
    ('Bench press', 62.5, [8, 8, 8, 7]),
    ('Overhead press', 40.0, [8, 8, 7]),
    ('Incline dumbbell', 22.0, [10, 9, 9]),
    ('Lateral raise', 10.0, [12, 12, 12]),
  ];
  Map<ExerciseInfo, List<SetEntry>> exercises(
    List<(String, double, List<int>)> rows,
  ) => {for (final (name, kg, reps) in rows) names[name]!: _sets(kg, reps)};
  final sixteenth = DateTime(2026, 12, 16, 18);
  return (
    [
      for (final workout in sample.workouts)
        if (workout.startedAt.day != 16 || workout.startedAt.month != 12)
          workout,
      _workout(sixteenth, exercises(last), plan: 'push-day'),
    ],
    _workout(DateTime(2026, 12, 22, 18), exercises(now), plan: 'push-day'),
  );
}

void main() {
  final sample = SampleHistory.load();
  final today = sample.today;
  final bench = _info('bench');
  final dips = _info('dips');
  final bike = _info('bike', kind: ExerciseKind.cardio);
  DateTime day(int day) => DateTime(2026, 12, day, 18);

  AchievementReport achievements(
    List<PastWorkout> history, {
    DateTime? on,
    int goal = 3,
  }) => achievementReport(
    history,
    today: on ?? today,
    weeklyGoal: goal,
    bodyWeights: const [],
  );

  /// [count] workouts from the Monday [monday] on.
  List<PastWorkout> week(DateTime monday, [int count = 3]) => [
    for (var i = 0; i < count; i++)
      _workout(DateTime(monday.year, monday.month, monday.day + i, 18), {
        bench: _sets(50, [8]),
      }),
  ];

  group('the summary', () {
    test('has the changes and the new best of the picture finish', () {
      final (history, workout) = _finish(sample);

      final summary = workoutSummary(history, workout);

      expect(summary.changes.map((c) => changeText(c, WeightUnit.kg)), [
        '+2.5 kg',
        '+2 reps',
        'Same',
        '+2 reps',
      ]);
      expect(summary.comparedWith, DateTime(2026, 12, 16, 18));
      expect(summary.doneThisWeek, 2);
      final best = summary.newBests.single;
      expect(
        (best.exercise.name, best.kg, best.previousKg),
        ('Bench press', 62.5, 60.0),
      );
      expect(best.date, workout.startedAt);
    });

    test('compares the reps of as many sets as were done now', () {
      final history = [
        _workout(day(16), {
          bench: _sets(40, [8, 7, 6]),
        }),
      ];
      final now = _workout(day(22), {
        bench: _sets(40, [8]),
      });

      expect(workoutSummary(history, now).changes.single.reps, 0);
    });

    test('takes the same plan first, else the last time', () {
      final history = [
        _workout(day(20), {
          bench: _sets(70, [5]),
          dips: _sets(10, [5]),
        }, plan: 'other'),
        _workout(day(14), {
          bench: _sets(50, [5]),
        }),
      ];
      final now = _workout(day(22), {
        bench: _sets(55, [5]),
        dips: _sets(5, [5]),
      });

      final summary = workoutSummary([now, ...history], now);

      expect(summary.changes.map((c) => c.kg), [5, -5]);
      expect(summary.changes.map((c) => c.previousKg), [50, 10]);
      // The two changes are measured from different days.
      expect(summary.comparedWith, isNull);
      expect(changeSinceText(null, day(22)), 'Change since last time');
      expect(summary.newBests, isEmpty);
    });

    test('takes the last time of the plan that had the exercise', () {
      final history = [
        _workout(day(8), {
          dips: _sets(20, [5]),
        }),
        _workout(day(15), {
          bench: _sets(50, [5]),
        }),
        _workout(day(20), {
          dips: _sets(10, [5]),
        }, plan: 'other'),
      ];
      final now = _workout(day(22), {
        dips: _sets(25, [5]),
      });

      final summary = workoutSummary([now, ...history], now);

      expect(summary.changes.single.previousKg, 20);
      expect(summary.comparedWith, day(8));
    });

    test('counts weights as equal that look the same', () {
      // Both are written as 132.5 lb.
      final history = [
        _workout(day(16), {
          bench: _sets(60, [8]),
        }),
      ];
      final now = _workout(day(22), {
        bench: _sets(60.1, [9]),
      });

      final summary = workoutSummary(history, now, unit: WeightUnit.lb);

      expect(summary.changes.single.kg, 0);
      expect(changeText(summary.changes.single, WeightUnit.lb), '+1 rep');
      expect(summary.newBests, isEmpty);
      expect(
        achievementReport(
          [...history, now],
          today: day(22),
          weeklyGoal: 3,
          bodyWeights: const [],
          unit: WeightUnit.lb,
        ).records,
        isEmpty,
      );
    });

    test('has no comparisons the first time', () {
      final now = _workout(day(22), {
        bench: _sets(50, [8]),
        dips: const [],
      }, plan: null);

      final summary = workoutSummary([], now);

      expect(summary.changes.single.isFirstTime, isTrue);
      expect(summary.comparedWith, isNull);
      expect(summary.newBests, isEmpty);
      expect(summary.doneThisWeek, 1);
    });

    test('compares the time of cardio', () {
      const before = SetEntry.cardio(seconds: 600, level: 3);
      const now = SetEntry.cardio(seconds: 720, level: 3);
      final history = [
        _workout(day(16), {
          bike: [before],
        }),
      ];

      final change = workoutSummary(
        history,
        _workout(day(22), {
          bike: [now],
        }),
      ).changes.single;

      expect((change.seconds, change.kg, change.reps), (120, 0.0, 0));
    });

    test('lists new bests once each, the largest gain first', () {
      final history = [
        _workout(day(16), {
          bench: _sets(100, [5]),
          dips: _sets(0, [8]),
          bike: const [SetEntry.cardio(seconds: 600, level: 3)],
        }),
        _workout(day(18), {
          dips: _sets(10, [8]),
        }),
      ];
      final now = _workout(day(22), {
        bench: [
          ..._sets(105, [3]),
          ..._sets(110, [1]),
          ..._sets(100, [5]),
        ],
        dips: _sets(15, [8]),
      });

      final bests = workoutSummary(history, now).newBests;

      expect(bests.map((b) => (b.exercise.id, b.previousKg, b.kg)), [
        ('dips', 10.0, 15.0),
        ('bench', 100.0, 110.0),
      ]);
    });

    test('adding weight to a bodyweight exercise is a new best', () {
      final history = [
        _workout(day(16), {
          dips: _sets(0, [8]),
        }),
      ];
      final now = _workout(day(22), {
        dips: _sets(5, [8]),
      });

      expect(workoutSummary(history, now).newBests.single.previousKg, 0);
    });
  });

  group('the achievements', () {
    test('of the sample history are those of the picture', () {
      final report = achievements(sample.workouts);

      expect(report.records, hasLength(12));
      expect(report.newBests, hasLength(report.newBestCount));
      expect(report.newBests.first, same(report.records.first));
      final front = report.records.first;
      expect(
        (front.exercise.name, front.kg, front.previousKg),
        ('Front squat', 70.0, 67.5),
      );
      expect(
        report.records.map((r) => r.exercise.name),
        containsAllInOrder(['Front squat', 'Barbell row', 'Bench press']),
      );
      expect(
        report.weeksInARow.map((m) => (m.target, m.current, m.reachedOn)),
        [(3, 3, DateTime(2026, 12, 20)), (7, 3, null)],
      );
      expect(
        report.workouts.map(
          (m) => (m.target, m.current, m.reachedOn?.month, m.reachedOn?.day),
        ),
        [
          (1, 51, 8, 19),
          (10, 51, 9, 9),
          (25, 51, 10, 14),
          (50, 51, 12, 19),
          (100, 51, null, null),
        ],
      );
    });

    test('count weeks in a row across the new year', () {
      final history = [
        ...week(DateTime(2026, 12, 21)),
        ...week(DateTime(2026, 12, 28)),
        ...week(DateTime(2027, 1, 4)),
        ...week(DateTime(2027, 1, 11), 1),
      ];

      final row = achievements(history, on: DateTime(2027, 1, 12)).weeksInARow;

      expect(row.first.current, 3);
      expect(row.first.reachedOn, DateTime(2027, 1, 10));
    });

    test('count the running week once it reached the goal', () {
      final history = [
        ...week(DateTime(2026, 12, 7)),
        ...week(DateTime(2026, 12, 14)),
        ...week(DateTime(2026, 12, 21)),
      ];

      final row = achievements(history, on: DateTime(2026, 12, 23)).weeksInARow;

      expect(row.first.current, 3);
      expect(row.first.reachedOn, DateTime(2026, 12, 23, 18));
    });

    test('keep a reached row after it broke', () {
      final history = [
        ...week(DateTime(2026, 11, 2)),
        ...week(DateTime(2026, 11, 9)),
        ...week(DateTime(2026, 11, 16)),
        ...week(DateTime(2026, 12, 14)),
      ];

      final row = achievements(history).weeksInARow;

      expect(row.first.current, 1);
      expect(row.first.reachedOn, DateTime(2026, 11, 22));
    });

    test('measure all weeks with the current goal', () {
      final history = [
        ...week(DateTime(2026, 11, 30), 2),
        ...week(DateTime(2026, 12, 7), 2),
        ...week(DateTime(2026, 12, 14), 2),
      ];

      expect(achievements(history).weeksInARow.first.current, 0);
      expect(achievements(history, goal: 2).weeksInARow.first.current, 3);
    });

    test('without workouts show the first targets as open', () {
      final report = achievements([]);

      expect(report.records, isEmpty);
      expect(report.weeksInARow.map((m) => (m.target, m.current)), [(3, 0)]);
      expect(report.workouts.map((m) => (m.target, m.reachedOn)), [(1, null)]);
    });
  });

  test('counts the new bests of each exercise and of all', () {
    final history = [
      for (final (i, kg) in <double>[50, 55, 55, 60].indexed)
        _workout(day(1 + i), {
          bench: _sets(kg, [5]),
          dips: _sets(kg, [5]),
        }),
    ];

    final report = achievements(history);

    expect(report.records.map((b) => b.count), [2, 2]);
    expect(report.newBestCount, 4);
    expect(workoutSummary(history, history[1]).newBests.first.count, 1);
    expect(achievements(history.sublist(0, 3)).newBestCount, 2);
  });

  test('goes on with the targets without end', () {
    final history = [
      for (var i = 0; i < 210; i++)
        _workout(DateTime(2025, 1, 6 + i * 7, 18), {
          bench: _sets(50, [8]),
        }),
    ];

    final report = achievements(history, on: history.last.startedAt, goal: 1);

    expect(report.weeksInARow.map((m) => m.target), [
      3, 7, 13, 26, 39, 52, 78, 104, 130, 156, 182, 208, 234, //
    ]);
    expect(report.workouts.map((m) => m.target), [
      1, 10, 25, 50, 100, 200, 300, //
    ]);
  });

  test('a change against nothing is the first time', () {
    final done = _workout(DateTime(2026, 12, 1), {
      _info('row'): _sets(20, [8]),
    }).exercises.single;

    expect(exerciseChange(done, const [], WeightUnit.kg).isFirstTime, isTrue);
  });

  group('the milestones of a workout', () {
    PastWorkout on(int d) => _workout(day(d), {
      bench: _sets(50, [8]),
    });

    test('are those reached up to and with it, also before saving', () {
      // Monday to Wednesday of one week.
      final history = [on(14), on(15)];

      final third = workoutSummary(
        history,
        on(16),
        bodyWeights: [BodyWeightEntry(date: day(16), kg: 80)],
      ).milestones;

      expect(third.weeksInARow, isEmpty);
      expect(third.workouts, isEmpty);
      expect(third.timesBodyWeight.single.factor, 0.5);
      expect(third.first, day(14));
      expect(
        workoutSummary(
          history,
          history.first,
        ).milestones.workouts.single.target,
        1,
      );
    });

    test('count weight lifted and ignore later workouts', () {
      final heavy = _workout(day(14), {
        bench: _sets(1000, [10]),
      });

      final reached = workoutSummary([heavy, on(20)], heavy).milestones;

      expect(reached.weightLifted.single.target, 10000);
      expect(reached.workouts.single.target, 1);
    });
  });

  test('the best is the heaviest weight and the day it was first reached', () {
    final history = [
      for (final (day, kg) in [(1, 60.0), (3, 62.5), (5, 62.5), (7, 50.0)])
        _workout(DateTime(2026, 12, day), {
          bench: _sets(kg, [8]),
        }),
    ];

    final best = exerciseBest(history, bench.id)!;

    expect((best.kg, best.date, best.count), (62.5, DateTime(2026, 12, 3), 1));
    expect(exerciseBest(history, 'never'), isNull);
  });

  test('more help on an assisted machine is no new best', () {
    final dip = _info('assisted-dip');
    final now = _workout(DateTime(2026, 2, 8), {
      dip: _sets(30, [8]),
    });
    final history = [
      _workout(DateTime(2026, 2), {
        dip: _sets(20, [8]),
      }),
      now,
    ];

    expect(workoutSummary(history, now).newBests, isEmpty);
    expect(exerciseBest(history, dip.id), isNull);
  });

  test('the first time is no new best', () {
    expect(isNewBest(60, null, WeightUnit.kg), isFalse);
    expect(isNewBest(60.1, 60, WeightUnit.kg), isFalse);
    expect(isNewBest(62.5, 60, WeightUnit.kg), isTrue);
  });

  group('kinds of sets', () {
    SetEntry set(SetKind kind, double kg, [int reps = 8]) =>
        SetEntry.strength(reps: reps, kg: kg, kind: kind);

    PastWorkout at(int date, List<SetEntry> sets) =>
        _workout(day(date), {bench: sets});

    test('only normal sets give changes and new bests', () {
      final history = [
        at(16, [set(SetKind.warmUp, 90), set(SetKind.normal, 60)]),
      ];
      final now = at(22, [
        set(SetKind.normal, 62.5),
        set(SetKind.windDown, 100),
      ]);

      final summary = workoutSummary(history, now);

      expect(summary.changes.single.previousKg, 60);
      expect(summary.changes.single.kg, 2.5);
      expect(summary.newBests.single.kg, 62.5);
    });

    test('warm-ups alone compare nothing and are no record', () {
      final history = [
        at(16, [set(SetKind.normal, 60)]),
      ];
      final now = at(22, [set(SetKind.warmUp, 80)]);

      final summary = workoutSummary(history, now);

      expect(summary.changes.where((c) => c.isCompared), isEmpty);
      expect(summary.newBests, isEmpty);
      expect(achievements([now]).newBests, isEmpty);
    });
  });
}
