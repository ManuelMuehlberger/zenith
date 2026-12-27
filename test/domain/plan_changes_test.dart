import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/plan_changes.dart';
import 'package:zenith/domain/plan_trace.dart';
import 'package:zenith/domain/session.dart';

ExerciseInfo _info(String id, [ExerciseKind kind = ExerciseKind.strength]) =>
    ExerciseInfo(id: id, name: id, kind: kind, equipment: Equipment.barbell);

PlannedExercise _planned(String id, String exercise, int sets, {int kg = 60}) =>
    PlannedExercise(
      id: id,
      exercise: _info(exercise),
      sets: List.filled(sets, SetEntry.strength(reps: 8, kg: kg.toDouble())),
      restSeconds: 90,
    );

/// [logged] of [sets] sets are done.
SessionExercise _done(String id, String exercise, int logged, {int? sets}) =>
    SessionExercise(
      id: id,
      exercise: _info(exercise),
      restSeconds: 90,
      sets: [
        for (var i = 0; i < (sets ?? logged); i++)
          SessionSet(
            id: '$id-$i',
            planned: const SetEntry.strength(reps: 8, kg: 60),
            logged: i < logged
                ? const SetEntry.strength(reps: 5, kg: 80)
                : null,
          ),
      ],
    );

WorkoutPlan _plan(List<PlannedExercise> exercises) => WorkoutPlan(
  id: 'push',
  name: 'Push day',
  style: CoverStyle.rings,
  color: CoverColor.steel,
  folderId: 'f',
  exercises: exercises,
);

final _push = _plan([
  _planned('p1', 'bench', 4),
  _planned('p2', 'press', 3),
  _planned('p3', 'push down', 3),
]);

final _asPlanned = [
  _done('a', 'bench', 4),
  _done('b', 'press', 3),
  _done('c', 'push down', 3),
];

final _trace = PlanTrace.of(_push, _asPlanned);

List<String> _lines(
  List<SessionExercise> today, {
  PlanTrace? trace,
  WorkoutPlan? plan,
}) => [
  for (final change in planChanges(trace ?? _trace, today, plan ?? _push))
    [
      change.kind.name,
      change.exercise.id,
      if (change.replaced case final old?) 'for ${old.id}',
      if (change.sets case final sets?) '$sets was ${change.was}',
      for (final set in [...change.warmUps, ...change.windDowns])
        '${set.kind.name} ${set.kg.round()}',
    ].join(' '),
];

PlannedExercise _fresh(ExerciseInfo exercise) => PlannedExercise(
  id: 'new-${exercise.id}',
  exercise: exercise,
  sets: exercise.kind == ExerciseKind.cardio
      ? const [SetEntry.cardio(seconds: 600, level: 5)]
      : List.filled(3, const SetEntry.strength(reps: 10, kg: 30)),
  restSeconds: 75,
);

/// The plan with everything that is offered, as `exercise: sets x kg`.
List<String> _kept(
  List<SessionExercise> today, {
  PlanTrace? trace,
  WorkoutPlan? plan,
}) {
  final changed = withChanges(
    plan ?? _push,
    planChanges(trace ?? _trace, today, plan ?? _push),
    plannedFor: _fresh,
  );
  return [
    for (final e in changed.exercises)
      '${e.exercise.id}: ${e.sets.length} x ${e.sets.firstOrNull?.kg.round()}',
  ];
}

void main() {
  group('nothing changed', () {
    test('as planned, also with other weights and reps', () {
      expect(_lines(_asPlanned), isEmpty);
    });

    test('by sets that were not logged and another order', () {
      expect(
        _lines([
          _done('c', 'push down', 0, sets: 3),
          _done('a', 'bench', 2, sets: 4),
          _done('b', 'press', 0, sets: 3),
        ]),
        isEmpty,
      );
    });

    test('by an added set or exercise that was not logged', () {
      expect(
        _lines([
          _done('a', 'bench', 4, sets: 5),
          ..._asPlanned.skip(1),
          _done('x', 'fly', 0, sets: 3),
        ]),
        isEmpty,
      );
    });
  });

  test('an added set is offered and repeats the last planned one', () {
    final today = [_done('a', 'bench', 5), ..._asPlanned.skip(1)];

    expect(_lines(today), ['sets bench 5 was 4']);
    expect(_kept(today).first, 'bench: 5 x 60');
  });

  test('an added exercise comes to the place it had today', () {
    final today = [
      _done('x', 'fly', 1, sets: 3),
      _asPlanned[0],
      _done('y', 'dip', 2),
      _done('z', 'curl', 2),
      ..._asPlanned.skip(1),
    ];

    expect(_lines(today), ['added fly', 'added dip', 'added curl']);
    expect(_kept(today), [
      'fly: 3 x 30',
      'bench: 4 x 60',
      'dip: 3 x 30',
      'curl: 3 x 30',
      'press: 3 x 60',
      'push down: 3 x 60',
    ]);
  });

  test('a removed exercise is taken out, after the neighbours are used', () {
    final today = [_asPlanned[0], _done('x', 'fly', 3), _asPlanned[2]];

    expect(_lines(today), ['added fly', 'removed press']);
    expect(_kept(today), ['bench: 4 x 60', 'fly: 3 x 30', 'push down: 3 x 60']);
  });

  test('removed and added again is the same exercise', () {
    final today = [
      _asPlanned[0],
      _asPlanned[2],
      _done('x', 'press', 0, sets: 3),
    ];
    expect(_lines(today), isEmpty);

    today.last = _done('x', 'press', 4);
    expect(_lines(today), ['sets press 4 was 3']);
  });

  test('added and removed on the same day leaves nothing', () {
    expect(_lines(_asPlanned), isEmpty);
    expect(_lines([..._asPlanned, _done('x', 'fly', 0, sets: 3)]), isEmpty);
  });

  test('the same exercise twice in a plan', () {
    final plan = _plan([
      _planned('p1', 'bench', 2),
      _planned('p2', 'bench', 3),
    ]);
    final start = [_done('a', 'bench', 2), _done('b', 'bench', 3)];
    final trace = PlanTrace.of(plan, start);

    expect(
      _lines(
        [_done('a', 'bench', 2), _done('b', 'bench', 4)],
        trace: trace,
        plan: plan,
      ),
      ['sets bench 4 was 3'],
    );
    final withoutFirst = [start[1]];
    expect(_kept(withoutFirst, trace: trace, plan: plan), ['bench: 3 x 60']);
    expect(planChanges(trace, withoutFirst, plan).single.plannedId, 'p1');
  });

  group('switched', () {
    test('keeps sets and rest, with the weight of the new one', () {
      final today = [_done('d', 'dumbbell', 4), ..._asPlanned.skip(1)];
      final trace = _trace.switched('a', 'd', oldStays: false);

      expect(_lines(today, trace: trace), ['switched dumbbell for bench']);
      final changed = withChanges(
        _push,
        planChanges(trace, today, _push),
        plannedFor: _fresh,
      );
      final first = changed.exercises.first;
      expect(first.restSeconds, 90);
      expect(first.sets.map((s) => (s.reps, s.kg)).toSet(), {(8, 30)});
      expect(first.sets, hasLength(4));
      expect(changed.folderId, 'f');
      expect(changed.name, 'Push day');
    });

    test('after some sets counts both parts', () {
      final trace = _trace.switched('a', 'd', oldStays: true);
      final today = [
        _done('a', 'bench', 2),
        _done('d', 'dumbbell', 2),
        ..._asPlanned.skip(1),
      ];

      expect(_lines(today, trace: trace), ['switched dumbbell for bench']);
      expect(_kept(today, trace: trace), [
        'dumbbell: 4 x 30',
        'press: 3 x 60',
        'push down: 3 x 60',
      ]);
    });

    test('after some sets and then not done is no change', () {
      final trace = _trace.switched('a', 'd', oldStays: true);

      expect(
        _lines([
          _done('a', 'bench', 2),
          _done('d', 'dumbbell', 0, sets: 2),
          ..._asPlanned.skip(1),
        ], trace: trace),
        isEmpty,
      );
    });

    test('after all sets is an added exercise', () {
      final trace = _trace.switched('a', 'd', oldStays: true);
      final today = [
        _done('a', 'bench', 4),
        _done('d', 'dumbbell', 2),
        ..._asPlanned.skip(1),
      ];

      expect(_lines(today, trace: trace), ['added dumbbell']);
      expect(_kept(today, trace: trace).take(2), [
        'bench: 4 x 60',
        'dumbbell: 3 x 30',
      ]);
    });

    test('after a set was added keeps that set too', () {
      final trace = _trace.switched('a', 'd', oldStays: false);
      final today = [_done('d', 'dumbbell', 5), ..._asPlanned.skip(1)];

      expect(_lines(today, trace: trace), [
        'switched dumbbell for bench 5 was 4',
      ]);
      expect(_kept(today, trace: trace).first, 'dumbbell: 5 x 30');
    });

    test('twice tells only where it ended', () {
      final trace = _trace
          .switched('a', 'd', oldStays: false)
          .switched('d', 'e', oldStays: false);

      expect(
        _lines([
          _done('e', 'machine', 0, sets: 4),
          ..._asPlanned.skip(1),
        ], trace: trace),
        ['switched machine for bench'],
      );
    });

    test('and back again is no change', () {
      final trace = _trace
          .switched('a', 'd', oldStays: true)
          .switched('d', 'e', oldStays: false);

      expect(
        _lines([
          _done('a', 'bench', 2),
          _done('e', 'bench', 2),
          ..._asPlanned.skip(1),
        ], trace: trace),
        isEmpty,
      );
    });

    test('and then removed leaves the planned one out', () {
      final trace = _trace.switched('a', 'd', oldStays: false);

      expect(_lines(_asPlanned.sublist(1), trace: trace), ['removed bench']);
    });

    test('from strength to cardio takes the usual sets of the new one', () {
      final trace = _trace.switched('a', 'd', oldStays: false);
      final today = [
        SessionExercise(
          id: 'd',
          exercise: _info('bike', ExerciseKind.cardio),
          sets: const [],
          restSeconds: 0,
        ),
        ..._asPlanned.skip(1),
      ];

      expect(_kept(today, trace: trace).first, 'bike: 1 x 0');
    });
  });

  group('a plan that was changed meanwhile', () {
    test('gets only what still fits', () {
      final today = [
        _done('a', 'bench', 5),
        _done('x', 'fly', 3),
        _done('c', 'push down', 3),
      ];
      // Bench press is gone, fly was added already and press is left.
      final changed = _plan([
        _planned('p2', 'press', 3),
        _planned('p9', 'fly', 3),
      ]);

      expect(_lines(today, plan: changed), ['removed press']);
      expect(_kept(today, plan: changed), ['fly: 3 x 60']);
    });

    test('that has the sets already is not asked again', () {
      final changed = _plan([_planned('p1', 'bench', 5)]);

      expect(
        _lines([_done('a', 'bench', 5), ..._asPlanned.skip(1)], plan: changed),
        isEmpty,
      );
    });

    test('with another exercise in that place stays as it is', () {
      final changed = _plan([_planned('p1', 'machine', 4)]);
      final trace = _trace.switched('a', 'd', oldStays: false);

      expect(
        _lines(
          [_done('d', 'dumbbell', 4), ..._asPlanned.skip(1)],
          trace: trace,
          plan: changed,
        ),
        isEmpty,
      );
    });

    test('between showing and keeping is not broken', () {
      final changes = planChanges(_trace, [
        _done('a', 'bench', 5),
        _done('x', 'fly', 3),
      ], _push);

      final result = withChanges(_plan([]), changes, plannedFor: _fresh);

      expect(result.exercises.map((e) => e.exercise.id), ['fly']);
    });
  });

  group('warm-ups and wind-downs', () {
    const warmUp = SetEntry.strength(reps: 10, kg: 30, kind: SetKind.warmUp);
    const windDown = SetEntry.strength(
      reps: 12,
      kg: 40,
      kind: SetKind.windDown,
    );
    const normal = SetEntry.strength(reps: 8, kg: 60);

    PlannedExercise planned(List<SetEntry> sets) => PlannedExercise(
      id: 'p1',
      exercise: _info('bench'),
      sets: sets,
      restSeconds: 90,
    );

    /// Every set of [sets] is logged.
    SessionExercise logged(
      List<SetEntry> sets, {
      String exercise = 'bench',
      String id = 'a',
    }) => SessionExercise(
      id: id,
      exercise: _info(exercise),
      restSeconds: 90,
      sets: [
        for (final (i, set) in sets.indexed)
          SessionSet(id: '$id-$i', planned: set, logged: set),
      ],
    );

    List<String> offered(List<SetEntry> plan, List<SetEntry> done) {
      final push = _plan([planned(plan)]);
      return _lines(
        [logged(done)],
        plan: push,
        trace: PlanTrace.of(push, [logged(plan)]),
      );
    }

    test('more of a kind than planned is offered with its values', () {
      expect(offered([normal], [warmUp, normal]), ['sets bench warmUp 30']);
      expect(offered([warmUp, normal], [warmUp, normal, windDown]), [
        'sets bench windDown 40',
      ]);
    });

    test('as planned, or left out, is no change', () {
      expect(offered([warmUp, normal, windDown], [warmUp, normal]), isEmpty);
      expect(
        offered([warmUp, normal, windDown], [warmUp, normal, windDown]),
        isEmpty,
      );
    });

    test('counts by kind, together with further sets', () {
      expect(offered([normal, normal], [warmUp, normal, normal, normal]), [
        'sets bench 3 was 2 warmUp 30',
      ]);
      // As many sets as planned, one of them turned into a warm-up today.
      expect(offered([normal, normal], [warmUp, normal]), [
        'sets bench warmUp 30',
      ]);
    });

    test('are kept in front and at the end', () {
      final push = _plan([
        planned([warmUp, normal]),
      ]);
      final done = [warmUp, warmUp.copyWith(kg: 45), normal, normal, windDown];
      final trace = PlanTrace.of(push, [
        logged([warmUp, normal]),
      ]);

      final kept = withChanges(
        push,
        planChanges(trace, [logged(done)], push),
        plannedFor: _fresh,
      );

      expect(
        [for (final set in kept.exercises.single.sets) (set.kind, set.kg)],
        [
          (SetKind.warmUp, 30),
          (SetKind.warmUp, 45),
          (SetKind.normal, 60),
          (SetKind.normal, 60),
          (SetKind.windDown, 40),
        ],
      );
    });

    test('a switched exercise keeps the kinds of the plan', () {
      final push = _plan([
        planned([warmUp, normal]),
      ]);
      final today = [
        logged([warmUp, normal], exercise: 'press', id: 'b'),
      ];
      final trace = PlanTrace.of(push, [
        logged([warmUp, normal]),
      ]).switched('a', 'b', oldStays: false);

      final kept = withChanges(
        push,
        planChanges(trace, today, push),
        plannedFor: _fresh,
      );

      expect(
        [for (final set in kept.exercises.single.sets) (set.kind, set.kg)],
        [(SetKind.warmUp, 0), (SetKind.normal, 30)],
      );
    });
  });

  test('switched between kinds starts plain, not as usually done', () {
    final push = _plan([_planned('a', 'bench', 1)]);
    final ride = [_done('b', 'press', 1)];
    final trace = PlanTrace.of(push, [
      _done('a', 'bench', 0, sets: 1),
    ]).switched('a', 'b', oldStays: false);
    final changed = withChanges(
      push,
      planChanges(trace, ride, push),
      plannedFor: (exercise) => PlannedExercise(
        id: 'new',
        exercise: exercise,
        sets: List.filled(5, const SetEntry.strength(reps: 5, kg: 30)),
        restSeconds: 90,
      ),
    ).exercises.single;

    // Between two strength exercises the old sets stay.
    expect(changed.sets, hasLength(1));
    expect(changed.sets.single.kg, 30);
  });

  test('a switched exercise keeps the way and the range of the plan', () {
    final push = _plan([
      _planned('a', 'bench', 1).copyWith(way: WeightWay.climbs, topReps: 12),
    ]);
    final today = [_done('b', 'press', 1)];
    final trace = PlanTrace.of(push, [
      _done('a', 'bench', 0, sets: 1),
    ]).switched('a', 'b', oldStays: false);

    final kept = withChanges(
      push,
      planChanges(trace, today, push),
      plannedFor: (exercise) => PlannedExercise(
        id: 'new',
        exercise: exercise,
        sets: const [SetEntry.strength(reps: 8, kg: 30)],
        restSeconds: 90,
      ),
    ).exercises.single;

    expect(
      (kept.exercise.id, kept.way, kept.range),
      ('press', WeightWay.climbs, 12),
    );
  });
}
