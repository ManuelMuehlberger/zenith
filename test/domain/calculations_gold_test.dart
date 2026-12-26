import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/dev/sample_session_store.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/calculations_gold.dart';
import 'package:zenith/domain/history.dart';
import 'package:zenith/domain/insights.dart';

import '../helpers/gold.dart';
import '../helpers/sample_history.dart';
import '../helpers/workouts.dart';
import 'package:zenith/domain/plan.dart';

final _bench = info('bench');
final _squat = info('squat');
final _start = DateTime(2025, 1, 6, 18);

DateTime _day(int days) =>
    DateTime(_start.year, _start.month, _start.day + days, 18);

List<GoldMoment> _gold(
  List<PastWorkout> history, {
  DateTime? today,
  List<BodyWeightEntry> weights = const [],
}) =>
    goldMoments(history, bodyWeights: weights, today: today ?? DateTime(2030));

/// Weekly single reps of 100 kg, then [last] a week later.
List<PastWorkout> _weekly(
  double last, {
  int before = 14,
  int after = 7,
  Map<int, double> other = const {},
}) => [
  for (var i = 0; i < before; i++)
    workout(_day(7 * i), {_bench: sets(other[i] ?? 100, 1)}),
  workout(_day(7 * (before - 1) + after), {_bench: sets(last, 1)}, id: 'jump'),
];

Iterable<GoldMoment> _jumps(
  List<PastWorkout> history, [
  List<BodyWeightEntry> weights = const [],
]) =>
    _gold(history, weights: weights).where((m) => m.kind == GoldKind.greatJump);

void main() {
  test('an empty history has no moments', () {
    expect(_gold([]), isEmpty);
  });

  test('every 50th workout and every 50th time of a plan', () {
    final history = [
      for (var i = 0; i < 101; i++)
        workout(_day(i), const {}, id: '$i', plan: i.isEven ? 'a' : null),
    ];

    final moments = _gold(history, today: _day(100));

    expect(moments.map((m) => (m.kind, m.number, m.workoutId)), [
      (GoldKind.workouts, 50, '49'),
      (GoldKind.planTimes, 50, '98'),
      (GoldKind.workouts, 100, '99'),
    ]);
    expect(goldMomentsOf(moments, history[98]).single.planId, 'a');
    // A deleted workout moves the moment on.
    final fewer = _gold([...history]..removeAt(0), today: _day(100));
    expect(fewer.first.workoutId, '50');
  });

  test('every full year since the first workout, also 29 February', () {
    final history = [
      workout(DateTime(2024, 2, 29, 9), const {}),
      workout(DateTime(2025, 2, 28, 9), const {}),
    ];

    final moments = _gold(history, today: DateTime(2028, 2, 29));

    expect(moments.map((m) => (m.number, m.day)), [
      (1, DateTime(2025, 2, 28)),
      (2, DateTime(2026, 2, 28)),
      (3, DateTime(2027, 2, 28)),
      (4, DateTime(2028, 2, 29)),
    ]);
    expect(goldMomentsOf(moments, history.last).single.number, 1);
    expect(goldMomentsOf(moments, history.first), isEmpty);
    expect(_gold(history, today: DateTime(2025, 2, 27)), isEmpty);
  });

  group('a great jump', () {
    test('needs 6%', () {
      final jump = _jumps(_weekly(106)).single;

      expect(jump.gainPercent, closeTo(6, 1e-9));
      expect((jump.exercise, jump.workoutId), (_bench, 'jump'));
      expect(jump.day, DateTime(2025, 4, 14));
      expect(_jumps(_weekly(105.9)), isEmpty);
    });

    test('is not there after a gap of 22 days, after 21 it is', () {
      expect(_jumps(_weekly(110, after: 21)), hasLength(1));
      expect(_jumps(_weekly(110, after: 22)), isEmpty);
    });

    test('needs the heaviest weight ever', () {
      expect(_jumps(_weekly(110, other: {0: 110})), isEmpty);
    });

    test('needs 8 earlier comparisons', () {
      expect(_jumps(_weekly(110, before: 14)), hasLength(1));
      expect(_jumps(_weekly(110, before: 13)), isEmpty);
    });

    test('needs 5% of the body weight', () {
      List<BodyWeightEntry> weights(double kg) => [
        for (var i = 0; i < 16; i++) BodyWeightEntry(date: _day(7 * i), kg: kg),
      ];

      expect(_jumps(_weekly(108), weights(150)), hasLength(1));
      expect(_jumps(_weekly(108), weights(170)), isEmpty);
    });

    test('comes at most once in 8 weeks, of one day the larger', () {
      List<PastWorkout> history(int later) => [
        for (var i = 0; i < 14; i++)
          workout(_day(7 * i), {_bench: sets(100, 1), _squat: sets(100, 1)}),
        workout(_day(98), {_bench: sets(110, 1), _squat: sets(112, 1)}),
        for (var i = 15; i < 14 + later; i++)
          workout(_day(7 * i), {_bench: sets(110, 1)}),
        workout(_day(98 + 7 * later), {_bench: sets(130, 1)}),
      ];

      expect(_jumps(history(7)).map((m) => m.exercise), [_squat]);
      expect(_jumps(history(8)).map((m) => m.exercise), [_squat, _bench]);
    });

    test('in the sample history is Face pull alone', () {
      final sample = SampleHistory.load();

      final jumps = goldMoments(
        sample.workouts,
        bodyWeights: sample.bodyWeight,
        today: sample.today,
      ).where((m) => m.kind == GoldKind.greatJump);

      expect(
        jumps.map((m) => (m.exercise!.name, m.day, m.gainPercent!.round())),
        [('Face pull', DateTime(2026, 12, 4), 25)],
      );
    });
  });

  test('more help on an assisted machine is no great jump', () {
    final dip = info('assisted-dip');
    final history = [
      for (var i = 0; i < 15; i++)
        workout(_day(7 * i), {dip: sets(i < 14 ? 20 : 40, 1)}),
    ];

    expect(_jumps(history), isEmpty);
  });

  test('the great jump of a running workout names its heaviest set', () {
    final stores = SampleStores(
      variant: SampleVariant.running,
      now: () => DateTime(2026, 12, 22, 18),
    );
    final data = (stores.session as SampleSessionStore).data;
    greatJump(data, logged: 2);

    final jump = greatJumpOf(
      data.history,
      stores.session.preview(),
      bodyWeights: const [],
      today: data.today,
    )!;

    expect((jump.exercise, jump.set), (0, 0));
    expect(jump.moment.gainPercent!.round(), 9);
    greatJump(data, logged: 0, whole: true);
    expect(
      greatJumpOf(
        data.history,
        stores.session.preview(),
        bodyWeights: const [],
        today: data.today,
      ),
      isNull,
    );
  });

  test('a heavy warm-up or wind-down is no great jump', () {
    for (final kind in [SetKind.warmUp, SetKind.windDown]) {
      final history = [
        ..._weekly(100),
        workout(_day(105), {
          _bench: [SetEntry.strength(reps: 1, kg: 150, kind: kind)],
        }),
      ];

      expect(_jumps(history), isEmpty, reason: kind.name);
    }
  });
}
