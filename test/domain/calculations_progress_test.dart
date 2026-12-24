import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/calculations_progress.dart';
import 'package:zenith/domain/calculations_records.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/profile.dart';

import '../helpers/progress_fixtures.dart';

final _today = DateTime(2026, 12, 22);

WorkoutProgress? _of(List<dynamic> history, {WorkoutPlan? plan}) =>
    progressOfWorkout(history.cast(), 'mixed', today: _today, plan: plan);

void main() {
  test('takes the times of the plan up to today, oldest first', () {
    final progress = _of([
      timeOf(DateTime(2026, 12, 9), {
        bench: lifted(50, [8]),
      }),
      timeOf(DateTime(2026, 12, 2), {
        bench: lifted(40, [8]),
      }),
      timeOf(DateTime(2026, 12, 3), {
        bench: lifted(90, [8]),
      }, plan: 'other'),
      timeOf(DateTime(2026, 12, 4), {
        bench: lifted(90, [8]),
      }, plan: null),
      timeOf(DateTime(2026, 12, 30), {
        bench: lifted(90, [8]),
      }),
    ])!;

    expect(progress.times.map((t) => t.startedAt.day), [2, 9]);
    expect(progress.bars, [320, 400]);
  });

  test('is nothing for a workout never done', () {
    expect(_of([]), isNull);
  });

  test('takes name and cover of the plan, of a deleted one the latest', () {
    final history = [
      timeOf(DateTime(2026, 12, 2), {
        bench: lifted(40, [8]),
      }, name: 'Old'),
      timeOf(
        DateTime(2026, 12, 9),
        {
          bench: lifted(40, [8]),
        },
        name: 'Newer',
        color: CoverColor.steel,
      ),
    ];
    const plan = WorkoutPlan(
      id: 'mixed',
      name: 'Renamed',
      style: CoverStyle.rings,
      color: CoverColor.night,
    );

    final current = _of(history, plan: plan)!;
    final deleted = _of(history)!;

    expect(current.name, 'Renamed');
    expect(current.cover.color, CoverColor.night);
    expect(deleted.name, 'Newer');
    expect(deleted.cover.color, CoverColor.steel);
  });

  test('keeps gaps where an exercise was skipped, added or swapped', () {
    final progress = _of([
      timeOf(DateTime(2026, 12, 1), {
        bench: lifted(40, [8]),
        pullUp: lifted(0, [6]),
      }),
      timeOf(DateTime(2026, 12, 8), {rower: rowed(600)}),
      timeOf(DateTime(2026, 12, 15), {
        pullUp: lifted(0, [9, 7]),
        bench: lifted(50, [8]),
      }),
    ])!;

    final gaps = {
      for (final MapEntry(key: id, value: row) in progress.exercises.entries)
        id: [for (final entry in row.entries) entry == null],
    };
    expect(gaps, {
      'bench': [false, true, false],
      'pull': [false, true, false],
      'row': [true, false, true],
    });
    expect(progress.rowsAt(2).map((row) => row.exercise.id), ['pull', 'bench']);
    // Against the time before that had it, not the one before.
    expect(progress.exercises['bench']!.entries.last!.change.kg, 10);
    expect(progress.exercises['pull']!.entries.last!.change.reps, 10);
    expect(progress.exercises['row']!.entries[1]!.change.isFirstTime, isTrue);
  });

  test('follows the one-rep max, without weight the reps, for cardio time', () {
    final progress = _of([
      timeOf(DateTime(2026, 12, 1), {
        bench: [
          ...lifted(60, [5]),
          ...lifted(50, [15]),
        ],
        pullUp: lifted(0, [6, 8]),
        rower: [...rowed(300), ...rowed(200)],
      }),
    ])!;

    final values = {
      for (final row in progress.exercises.values)
        row.measure: row.entries.single!.value,
    };
    expect(values, {
      // 50 kg × 15 beats 60 kg × 5.
      ProgressMeasure.weight: 75,
      ProgressMeasure.reps: 8,
      ProgressMeasure.time: 500,
    });
  });

  test('marks a time weaker than the one before that had the exercise', () {
    final progress = _of([
      timeOf(DateTime(2026, 12, 1), {
        bench: lifted(50, [8]),
      }),
      timeOf(DateTime(2026, 12, 4), {rower: rowed(600)}),
      timeOf(DateTime(2026, 12, 8), {
        bench: lifted(47.5, [8]),
      }),
      timeOf(DateTime(2026, 12, 15), {
        bench: lifted(47.5, [8]),
      }),
    ])!;

    expect(progress.exercises['bench']!.entries.map((e) => e?.weaker), [
      false,
      null,
      true,
      false,
    ]);
  });

  test('shows sets where nothing was ever lifted', () {
    final progress = _of([
      timeOf(DateTime(2026, 12, 1), {
        pullUp: lifted(0, [6, 8]),
      }),
      timeOf(DateTime(2026, 12, 8), {
        pullUp: lifted(0, [6, 8, 8]),
        rower: rowed(600),
      }),
    ])!;

    expect(progress.hasWeight, isFalse);
    expect(progress.bars, [2, 4]);
  });

  test('compares weights as they are written in the unit', () {
    final history = [
      timeOf(DateTime(2026, 12, 1), {
        bench: lifted(60, [8]),
      }),
      timeOf(DateTime(2026, 12, 8), {
        bench: lifted(60.05, [9]),
      }),
    ];

    final change = progressOfWorkout(
      history,
      'mixed',
      today: _today,
      unit: WeightUnit.lb,
    )!.exercises['bench']!.entries.last!.change;

    expect(change.kg, 0);
    expect(change.reps, 1);
  });

  test('follows added weight only if the latest and half of all had it', () {
    ProgressMeasure measure(List<double> kg) => _of([
      for (final (index, added) in kg.indexed)
        timeOf(DateTime(2026, 12, 1 + index), {
          pullUp: lifted(added, [8]),
        }),
    ])!.exercises['pull']!.measure;

    expect(measure([0, 10]), ProgressMeasure.weight);
    expect(measure([10, 0]), ProgressMeasure.reps);
    expect(measure([0, 0, 10]), ProgressMeasure.reps);
  });

  test('leaves a gap on a line of weights for a time without one', () {
    final entries = _of([
      for (final (index, added) in [10.0, 0.0, 10.0].indexed)
        timeOf(DateTime(2026, 12, 1 + index), {
          pullUp: lifted(added, [8]),
        }),
    ])!.exercises['pull']!.entries;

    expect(entries[1]!.value, isNull);
    expect(entries[1]!.weaker, isFalse);
    expect(entries[2]!.weaker, isFalse);
  });

  test('says the same change as the page of the past workout', () {
    final history = [
      timeOf(DateTime(2026, 12, 1), {
        bench: lifted(50, [8]),
      }),
      // The same workout without it, and another workout with more.
      timeOf(DateTime(2026, 12, 8), {rower: rowed(600)}),
      timeOf(DateTime(2026, 12, 9), {
        bench: lifted(60, [8]),
        pullUp: lifted(0, [5]),
      }, plan: 'other'),
      timeOf(DateTime(2026, 12, 15), {
        bench: lifted(55, [8]),
        pullUp: lifted(0, [7]),
      }),
    ];

    final progress = _of(history)!;
    final summary = workoutSummary(history, history.last);

    for (final change in summary.changes) {
      final there =
          progress.exercises[change.exercise.exercise.id]!.entries.last!.change;
      expect((there.kg, there.reps), (change.kg, change.reps));
    }
    // Bench against the same workout, pull up against the only other time.
    expect(summary.changes.map((c) => c.kg), [5, 0]);
    expect(summary.changes.map((c) => c.reps), [0, 2]);
  });
}
