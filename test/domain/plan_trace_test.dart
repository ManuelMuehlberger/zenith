import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/plan_changes.dart';
import 'package:zenith/domain/plan_trace.dart';
import 'package:zenith/domain/session.dart';

ExerciseInfo _exercise(String id) => ExerciseInfo(
  id: id,
  name: id,
  kind: ExerciseKind.strength,
  equipment: Equipment.barbell,
);

PlannedExercise _planned(String id, String exercise, int sets) =>
    PlannedExercise(
      id: id,
      exercise: _exercise(exercise),
      sets: List.filled(sets, const SetEntry.strength(reps: 8, kg: 60)),
      restSeconds: 90,
    );

SessionExercise _done(String id, String exercise) => SessionExercise(
  id: id,
  exercise: _exercise(exercise),
  sets: const [],
  restSeconds: 90,
);

final _plan = WorkoutPlan(
  id: 'push',
  name: 'Push day',
  style: CoverStyle.rings,
  color: CoverColor.steel,
  exercises: [
    _planned('p1', 'bench', 4),
    _planned('p2', 'press', 3),
    _planned('p3', 'bench', 2),
  ],
);

void main() {
  test('each exercise knows its place, also when it is there twice', () {
    final trace = PlanTrace.of(_plan, [
      _done('a', 'bench'),
      _done('b', 'bench'),
      _done('c', 'fly'),
    ]);

    expect(trace.holders, {'a': 'p1', 'b': 'p3'});
    expect(trace.plan.map((e) => (e.plannedId, e.slug, e.sets)), [
      ('p1', 'bench', 4),
      ('p3', 'bench', 2),
    ]);
  });

  test('what a repeated workout never had was not left out today', () {
    final today = [_done('a', 'bench')];
    final trace = PlanTrace.of(_plan, today);

    expect(planChanges(trace, today, _plan), isEmpty);
    expect(
      planChanges(trace, const [], _plan).map((c) => (c.kind, c.plannedId)),
      [(PlanChangeKind.removed, 'p1')],
    );
  });

  test('a replacement takes the place, a part with sets stays known', () {
    final start = PlanTrace.of(_plan, [_done('a', 'bench')]);

    final empty = start.switched('a', 'b', oldStays: false);
    expect(empty.holders, {'b': 'p1'});
    expect(empty.left, isEmpty);

    final twice = empty.switched('b', 'c', oldStays: true);
    expect(twice.holders, {'c': 'p1'});
    expect(twice.left, {'b': 'p1'});

    // An exercise that was added has no place to pass on.
    expect(twice.switched('x', 'y', oldStays: true), same(twice));
  });

  test('survives being stored', () {
    final trace = PlanTrace.of(_plan, [
      _done('a', 'bench'),
    ]).switched('a', 'b', oldStays: true);

    final read = PlanTrace.fromJson(trace.toJson());

    expect(read.plan, trace.plan);
    expect(read.holders, trace.holders);
    expect(read.left, trace.left);
  });

  test('keeps how many sets were warm-ups and wind-downs', () {
    const set = SetEntry.strength(reps: 8, kg: 40);
    final plan = WorkoutPlan(
      id: 'push',
      name: 'Push day',
      style: CoverStyle.rings,
      color: CoverColor.steel,
      exercises: [
        PlannedExercise(
          id: 'p1',
          exercise: _exercise('bench'),
          restSeconds: 90,
          sets: [
            set.copyWith(kind: SetKind.warmUp),
            set,
            set.copyWith(kind: SetKind.windDown),
          ],
        ),
      ],
    );
    final trace = PlanTrace.of(plan, [_done('a', 'bench')]);

    final read = PlanTrace.fromJson(trace.toJson());

    expect(read.others, {'p1': (warmUps: 1, windDowns: 1)});
    // Stored by an earlier version.
    expect(
      PlanTrace.fromJson(trace.toJson()..remove('others')).others,
      isEmpty,
    );
  });
}
