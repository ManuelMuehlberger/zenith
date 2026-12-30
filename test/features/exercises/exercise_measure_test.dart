import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/features/exercises/exercise_measure.dart';

import '../strength/strength_harness.dart';

ExerciseReport _report({
  double? bestKg,
  ExerciseKind kind = ExerciseKind.strength,
  List<ExerciseSession> sessions = const [],
}) => ExerciseReport(
  exercise: exercise('a', kind: kind),
  sessions: sessions,
  bestKg: bestKg,
);

ExerciseMeasure _of(ExerciseReport report) =>
    ExerciseMeasure.of(report, Timeframe.months6, today);

void main() {
  test('goes by weight, without it by reps, for cardio by time', () {
    const sets = [SetEntry.strength(reps: 8, kg: 40)];
    final heavy = session(sets, oneRepMaxKg: 50);
    expect(_of(_report(sessions: [heavy])), ExerciseMeasure.weight);
    expect(_of(_report()), ExerciseMeasure.reps);
    expect(_of(_report(kind: ExerciseKind.cardio)), ExerciseMeasure.time);
  });

  test('follows weight added only sometimes by the latest and by half', () {
    const bare = [SetEntry.strength(reps: 9, kg: 0)];
    const added = [SetEntry.strength(reps: 6, kg: 10)];
    ExerciseMeasure of(List<bool> weighted) => _of(
      _report(
        bestKg: 10,
        sessions: [
          for (final (index, had) in weighted.indexed)
            had
                ? session(added, ago: 30 - index, oneRepMaxKg: 12)
                : session(bare, ago: 30 - index),
        ],
      ),
    );

    expect(of([false, true]), ExerciseMeasure.weight);
    expect(of([true, false]), ExerciseMeasure.reps);
    expect(of([false, false, true]), ExerciseMeasure.reps);
    // In reps the number is that of the latest workout, not of the best.
    final mixed = [
      session(added, ago: 9, oneRepMaxKg: 12),
      session(bare, ago: 5),
      session(const [SetEntry.strength(reps: 4, kg: 0)]),
    ];
    expect(ExerciseMeasure.reps.current(mixed), 2);
  });

  test('the body weight alone does not make it follow the weight', () {
    final sessions = [
      session(
        const [SetEntry.strength(reps: 12, kg: 0)],
        ago: 9,
        oneRepMaxKg: 112,
        bodyKg: 80,
      ),
      session(
        const [SetEntry.strength(reps: 9, kg: 0)],
        oneRepMaxKg: 104,
        bodyKg: 80,
      ),
    ];

    expect(_of(_report(sessions: sessions)), ExerciseMeasure.reps);
    expect(ExerciseMeasure.reps.current(sessions), 0);
  });

  test('takes the latest estimate and the best count', () {
    final sessions = [
      session(const [SetEntry.strength(reps: 12, kg: 0)], oneRepMaxKg: 60),
      session(const [SetEntry.strength(reps: 8, kg: 0)], oneRepMaxKg: 50),
      session(const [SetEntry.strength(reps: 9, kg: 0)]),
    ];

    expect(ExerciseMeasure.weight.current(sessions), 1);
    expect(
      ExerciseMeasure.reps.current([
        for (final done in sessions) session(done.sets),
      ]),
      0,
    );
    expect(ExerciseMeasure.reps.valueOf(sessions.first), 12);
  });

  test('writes its values', () {
    expect(ExerciseMeasure.weight.text(75.9, WeightUnit.kg), '76 kg');
    expect(ExerciseMeasure.reps.text(1, WeightUnit.kg), '1 rep');
    expect(ExerciseMeasure.time.text(624, WeightUnit.kg), '10:24');
  });

  test('leaves the weight to its own column', () {
    const sets = [
      SetEntry.strength(reps: 8, kg: 60),
      SetEntry.strength(reps: 7, kg: 62.5),
    ];

    expect(repsOnlyText(sets, WeightUnit.kg), '8, 7 reps');
    expect(topWeightText(sets, WeightUnit.kg), '62.5 kg');
    expect(
      topWeightText(const [SetEntry.strength(reps: 8, kg: 0)], WeightUnit.kg),
      '',
    );
  });

  test('charts the timeframe, the weighted workouts only', () {
    const sets = [SetEntry.strength(reps: 8, kg: 60)];
    final old = session(sets, ago: 200, oneRepMaxKg: 70);
    final recent = session(sets, ago: 100, oneRepMaxKg: 76);
    final bare = session(const [SetEntry.strength(reps: 9, kg: 0)], ago: 20);
    final sessions = [old, recent, bare];
    List<ExerciseSession> charted(ExerciseMeasure measure, Timeframe frame) =>
        measure.charted(sessions, frame, today);

    expect(charted(ExerciseMeasure.weight, Timeframe.all), [old, recent]);
    expect(charted(ExerciseMeasure.reps, Timeframe.weeks4), [bare]);
    // Nothing in 7 days: the next longer timeframe that has a workout.
    expect(
      ExerciseMeasure.weight.frameFor(sessions, Timeframe.days7, today),
      Timeframe.months6,
    );
    expect(charted(ExerciseMeasure.weight, Timeframe.days7), [recent]);
    expect(ExerciseMeasure.weight.emptyFrames(sessions, today), {
      Timeframe.days7,
      Timeframe.weeks4,
    });
    expect(ExerciseMeasure.reps.emptyFrames(sessions, today), {
      Timeframe.days7,
    });
  });

  group('with the body weight', () {
    // Pull-ups at 78.4 kg: 10 kg × 8, then 15 kg × 8.
    final first = session(
      const [SetEntry.strength(reps: 8, kg: 10)],
      ago: 40,
      oneRepMaxKg: 88.4 * (1 + 8 / 30),
      bodyKg: 78.4,
    );
    final last = session(
      const [SetEntry.strength(reps: 8, kg: 15)],
      oneRepMaxKg: 93.4 * (1 + 8 / 30),
      bodyKg: 78.4,
    );
    const added = ExerciseMeasure.added;
    const bodyReps = ExerciseMeasure.bodyReps;
    const kg = WeightUnit.kg;

    test('has the max on top of the body', () {
      // 93.4 × (1 + 8/30) − 78.4 = 39.9
      expect(added.valueOf(last), closeTo(39.91, 0.01));
      expect(added.text(added.valueOf(last), kg), '+40 kg');
      expect(added.note(last, kg), 'on top of your 78 kg');
      expect(added.stepOf(last), 15);
      expect(added.lineOf(last), added.valueOf(last));
      // 88.4 × (1 + 8/30) − 78.4 = 33.6, so 34 and 40 kg.
      expect(
        added.gain([first, last], Timeframe.months6, today, kg),
        '+6 kg since November',
      );
    });

    test('has the reps it is worth without added weight', () {
      // 30 × (118.31 ÷ 78.4 − 1) = 15.3
      expect(bodyReps.valueOf(last), closeTo(15.27, 0.01));
      expect(bodyReps.text(bodyReps.valueOf(last), kg), '15 reps');
      expect(bodyReps.note(last, kg), 'without weight, worked out');
      expect(bodyReps.stepOf(last), 8);
      expect(bodyReps.setOf(last).kg, 15);
      // 30 × (111.97 ÷ 78.4 − 1) = 12.8, so 13 and 15 reps.
      expect(
        bodyReps.gain([first, last], Timeframe.all, today, kg),
        '+2 reps since November',
      );
    });

    test('is never below the reps that were done', () {
      // One rep counts as itself: 80 kg of 80 kg.
      final single = session(
        const [SetEntry.strength(reps: 1, kg: 0)],
        oneRepMaxKg: 80,
        bodyKg: 80,
      );
      expect(bodyReps.valueOf(single), 1);
      expect(added.valueOf(single), 0);
      // 1 × 20 kg is worth 30 × (100 ÷ 80 − 1) = 7.5 reps.
      final heavy = session(
        const [SetEntry.strength(reps: 1, kg: 20)],
        oneRepMaxKg: 100,
        bodyKg: 80,
      );
      expect(bodyReps.valueOf(heavy), 7.5);
      // Without added weight the reps are exactly those done.
      final bare = session(
        const [SetEntry.strength(reps: 12, kg: 0)],
        oneRepMaxKg: 80 * 1.4,
        bodyKg: 80,
      );
      expect(bodyReps.valueOf(bare).round(), 12);
    });

    test('works nothing out without a body weight', () {
      final ten = session(
        const [SetEntry.strength(reps: 8, kg: 10)],
        ago: 40,
        oneRepMaxKg: 12.7,
      );
      final bare = session(const [SetEntry.strength(reps: 12, kg: 0)], ago: 20);
      final more = session(const [
        SetEntry.strength(reps: 8, kg: 15),
      ], oneRepMaxKg: 19);
      final all = [ten, more, bare];

      expect(added.lineOf(more), isNull);
      expect(added.isMax(more), isFalse);
      expect(added.text(added.valueOf(more), kg, isMax: false), '+15 kg');
      expect(added.note(more, kg), 'Heaviest added weight');
      expect(added.current(all), 1);
      expect(
        added.gain([ten, bare, more], Timeframe.months6, today, kg),
        '+5 kg since November',
      );
      expect(bodyReps.lineOf(more), isNull);
      expect(bodyReps.valueOf(bare), 12);
      expect(bodyReps.note(bare, kg), 'Most reps');
      expect(bodyReps.current(all), 2);
      expect(bodyReps.gain(all, Timeframe.months6, today, kg), isNull);
    });

    test('has two views once weight was added to the body', () {
      ExerciseReport of(String id, List<ExerciseSession> sessions) =>
          ExerciseReport(exercise: exercise(id), sessions: sessions);
      final bare = session(const [SetEntry.strength(reps: 12, kg: 0)], ago: 1);
      ExerciseMeasure shown(ExerciseReport report, {bool? byWeight}) =>
          ExerciseMeasure.of(
            report,
            Timeframe.months6,
            today,
            byWeight: byWeight,
          );

      expect(shown(of('pull-up', [first, last])), added);
      // The latest one had no weight.
      expect(shown(of('pull-up', [first, bare])), bodyReps);
      expect(shown(of('pull-up', [first, bare]), byWeight: true), added);
      expect(ExerciseMeasure.hasViews(of('pull-up', [bare])), isFalse);
      expect(shown(of('pull-up', [bare])), ExerciseMeasure.reps);
      // Help instead of weight, and other exercises.
      for (final id in ['assisted-pull-up-machine', 'push-up']) {
        final report = of(id, [first, last]);
        expect(ExerciseMeasure.hasViews(report), isFalse, reason: id);
        expect(shown(report), ExerciseMeasure.weight, reason: id);
      }
    });
  });

  test('stands the stairs on the heaviest set', () {
    final done = session(const [
      SetEntry.strength(reps: 12, kg: 50),
      SetEntry.strength(reps: 3, kg: 60),
      SetEntry.strength(reps: 5, kg: 60),
    ]);

    expect(ExerciseMeasure.weight.stepOf(done), 60);
    expect(ExerciseMeasure.weight.setOf(done).reps, 5);
    expect(ExerciseMeasure.weight.setLabel, 'Heaviest set');
    expect(ExerciseMeasure.reps.stepOf(done), 12);
    expect(ExerciseMeasure.reps.setLabel, 'Best set');
  });

  test('writes the numbers on the steps', () {
    String on(ExerciseMeasure measure, double value, WeightUnit unit) =>
        measure.stepText(value, unit, withUnit: true);

    expect(ExerciseMeasure.weight.stepText(47.5, WeightUnit.kg), '47.5');
    expect(on(ExerciseMeasure.weight, 60, WeightUnit.lb), '132.5 lb');
    expect(on(ExerciseMeasure.reps, 12, WeightUnit.kg), '12 reps');
    expect(on(ExerciseMeasure.time, 90, WeightUnit.kg), '1:30');
  });
}
