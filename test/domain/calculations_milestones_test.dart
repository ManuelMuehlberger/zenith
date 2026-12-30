import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/calculations_milestones.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/history.dart';
import 'package:zenith/domain/insights.dart';

import '../helpers/workouts.dart';

void main() {
  final bench = info('bench');
  final curl = info('curl', equipment: Equipment.dumbbell);
  final press = info('press', equipment: Equipment.machine);
  final fly = info('fly', equipment: Equipment.cable);
  final dips = info('dips', equipment: Equipment.bodyweight);
  DateTime day(int day) => DateTime(2026, 3, day, 18);
  BodyWeightEntry body(int day, [double kg = 80]) =>
      BodyWeightEntry(date: DateTime(2026, 3, day), kg: kg);
  List<BodyWeightMilestone> times(
    List<PastWorkout> past,
    List<BodyWeightEntry> weights, {
    int today = 20,
  }) => bodyWeightMilestones(past, weights, today: day(today));

  group('times the body weight', () {
    test('lists the highest quarter of a day and the next open one', () {
      final steps = times(
        [
          workout(day(2), {bench: sets(40)}),
          workout(day(3), {bench: sets(100), curl: sets(20)}),
          workout(day(4), {bench: sets(100)}),
        ],
        [body(1)],
        today: 4,
      );

      expect(steps.map((s) => (s.factor, s.reachedOn, s.kg)), [
        (0.5, day(2), 40),
        (1.25, day(3), 100),
        (1.5, null, 100),
      ]);
      expect(steps.last.neededKg, 120);
      expect(steps.last.exercise, bench);
      expect(steps.last.needsBodyWeight, isFalse);
    });

    test('counts a body weight of 14 days before, not of 15', () {
      final history = [
        workout(day(15), {bench: sets(80)}),
      ];

      expect(times(history, [body(1)]).first.reachedOn, day(15));
      expect(
        times(history, [
          BodyWeightEntry(date: DateTime(2026, 2, 28), kg: 80),
        ]).single.factor,
        0.5,
      );
      // A later entry does not count for an earlier day.
      expect(times(history, [body(16)]).single.reachedOn, isNull);
    });

    test('asks for a body weight once the latest is too old', () {
      final history = [
        workout(day(2), {bench: sets(40)}),
      ];

      expect(times(history, [body(1)], today: 15).last.neededKg, 60);
      final late = times(history, [body(1)], today: 16).last;
      expect((late.needsBodyWeight, late.neededKg), (true, null));
    });

    test('with a first body weight the next step is above the lifts', () {
      final steps = times(
        [
          workout(day(2), {bench: sets(100)}),
        ],
        [body(18)],
      );

      expect(steps.single.reachedOn, isNull);
      expect((steps.single.factor, steps.single.neededKg), (1.5, 120));
    });

    test('counts free weights with at least one rep only', () {
      final steps = times(
        [
          workout(day(2), {
            press: sets(200),
            fly: sets(90),
            dips: sets(80),
            bench: sets(100, 0),
          }),
        ],
        [body(1)],
      );

      expect(steps.single.factor, 0.5);
      expect(steps.single.exercise, isNull);
    });
  });

  group('weight lifted', () {
    test('is reached on the day that crossed the target', () {
      final list = weightLiftedMilestones([
        workout(day(1), {press: sets(999, 10)}),
        workout(day(2), {press: sets(1, 10)}),
        workout(day(3), {press: sets(100)}),
      ]);

      expect(list.map((m) => (m.target, m.current, m.reachedOn)), [
        (10000, 10500, day(2)),
        (50000, 10500, null),
      ]);
    });

    test('goes on in steps of 1,000 tonnes', () {
      final list = weightLiftedMilestones([
        workout(day(1), {press: sets(400000, 10)}),
      ]);

      expect(list.map((m) => m.target ~/ 1000), [
        10, 50, 100, 250, 500, 1000, 2000, 3000, 4000, 5000, //
      ]);
      expect(list.last.reachedOn, isNull);
    });

    test('does not count help on an assisted machine', () {
      final assisted = info('assisted-dip', equipment: Equipment.machine);
      final list = weightLiftedMilestones([
        workout(day(1), {assisted: sets(2000, 10)}),
      ]);

      expect((list.first.current, list.first.reachedOn), (0, null));
    });

    test('of nothing is the first target', () {
      expect(weightLiftedMilestones([]).single.current, 0);
    });
  });

  test('a target of weight lifted knows its place', () {
    expect(
      [10, 50, 100, 250, 500, 1000, 2000].map((t) => liftedStep(t * 1000)),
      [0, 1, 2, 3, 4, 5, 6],
    );
  });
}
