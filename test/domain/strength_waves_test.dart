import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/domain/strength_waves.dart';

import '../features/strength/strength_harness.dart';

WaveSpan _span(List<ExerciseStrength> list, [Timeframe f = Timeframe.all]) =>
    WaveSpan(list, f, today);

void main() {
  test('is 1 before the first workout and then the last value', () {
    final bench = strength('a', percent: 50, ago: const [40, 2]);

    expect(ratioOn(bench, today.subtract(const Duration(days: 50))), 1);
    expect(ratioOn(bench, today.subtract(const Duration(days: 10))), 1);
    expect(ratioOn(bench, today), 1.5);
  });

  test('covers the timeframe, or the history where that is shorter', () {
    final list = [
      strength('a', ago: const [40, 2]),
    ];

    final week = _span(list, Timeframe.days7);
    expect((week.days, week.sinceStart), (7, false));
    final months = _span(list, Timeframe.months6);
    expect((months.days, months.sinceStart), (40, true));
    expect(months.dayAt(1), months.today);
    expect(months.dayAt(0), months.from);
    expect(week.pointsOf(list.single), hasLength(1));
    expect(months.pointsOf(list.single), hasLength(2));
  });

  test('picks the most done of each muscle, filled up below three', () {
    final list = [
      strength('chest one', ago: const [30, 20, 2]),
      strength('chest two'),
      strength('back', main: Muscle.back),
    ];
    final span = _span(list);

    expect(pickWaves(list, span).map((e) => e.exercise.id), [
      'chest one',
      'back',
      'chest two',
    ]);
    expect(
      pickWaves(list, span, muscle: Muscle.back).map((e) => e.exercise.id),
      ['back'],
    );
  });

  test('takes at most five, and only repeated ones', () {
    final list = [
      for (final (i, muscle) in Muscle.values.indexed)
        strength('e$i', main: muscle),
      strength('once', ago: const [2]),
    ];

    final picked = pickWaves(list, _span(list));

    expect(picked, hasLength(waveLimit));
    expect(picked.map((e) => e.exercise.id), isNot(contains('once')));
  });

  test('orders the most done by their gain', () {
    final list = [
      strength('small', percent: 5, ago: const [30, 20, 2]),
      strength('large', percent: 50, ago: const [30, 20, 2]),
      strength('rare', percent: 90, ago: const [2]),
    ];

    expect(mostDone(list, 2).map((e) => e.exercise.id), ['large', 'small']);
  });

  test('averages ratios, for muscles too', () {
    final list = [
      strength('a', percent: 20),
      strength('b', percent: 40, main: Muscle.back),
    ];
    final span = _span(list);

    expect(averageGain(list, span.from, today), closeTo(0.3, 1e-9));
    expect(averageGain(const [], span.from, today), 0);
    final gains = muscleGains(list, span);
    expect(gains[Muscle.chest], closeTo(0.2, 1e-9));
    expect(gains[Muscle.back], closeTo(0.4, 1e-9));
  });

  test('counts all exercises of a muscle once one was trained lately', () {
    final list = [
      strength('a', percent: 20, ago: const [40, 2]),
      strength('rested', percent: 40, ago: const [60, 30]),
      strength('back', main: Muscle.back, ago: const [60, 30]),
    ];
    final span = _span(list, Timeframe.days7);

    final gains = muscleGains(list, span);

    final headline = averageGain(list.take(2), span.from, today);
    expect(gains[Muscle.chest], closeTo(headline, 1e-9));
    expect(gains.containsKey(Muscle.back), isFalse);
  });

  test('has curves from the start to today, and their average', () {
    final a = strength('a', percent: 20);
    final b = strength('b', percent: 40);
    final span = _span([a, b]);

    final curves = [waveCurve(a, span), waveCurve(b, span)];
    final average = averageCurve(curves);

    expect(curves.first, hasLength(waveSteps + 1));
    expect(curves.first.first, 1);
    expect(curves.first.last, closeTo(1.2, 1e-9));
    expect(average.first, 0);
    expect(average.last, closeTo(0.3, 1e-9));
    for (var i = 1; i < average.length; i++) {
      expect(average[i], greaterThanOrEqualTo(average[i - 1] - 1e-9));
    }
    expect(averageCurve(const []), everyElement(0));
    expect(anyRepeated([a]), isTrue);
  });

  test('grows from 0, fully from 140% on', () {
    expect(growthOf(const [1])(1), 0);
    expect(growthOf(const [1, 2.4])(1), closeTo(1, 1e-9));
    expect(growthOf(const [1, 1.5])(0), 0);
    expect(growthOf(const [1, 1.5])(1), lessThan(1));
  });

  test('rests in a long time without the exercise', () {
    Set<int> rests(List<int> ago, [Timeframe frame = Timeframe.all]) {
      final e = strength('a', ago: ago);
      return restSteps(e, _span([e], frame));
    }

    // One step is five days here.
    final before = [for (var ago = 420; ago >= 315; ago -= 7) ago];
    expect(rests([...before, 105, 98]), {
      for (var step = 22; step < 63; step++) step,
      // And from the last one up to today.
      for (var step = 65; step <= waveSteps; step++) step,
    });
    expect(rests([for (var ago = 420; ago >= 0; ago -= 7) ago]), isEmpty);
    // It began before the timeframe.
    expect(rests(before, Timeframe.weeks4), hasLength(waveSteps + 1));
  });

  test('all rest only where each one that has begun rests', () {
    Set<int> rests(List<List<int>> each) {
      final list = [
        for (final (i, ago) in each.indexed) strength('e$i', ago: ago),
      ];
      return allRestSteps(list, _span(list, Timeframe.all));
    }

    final weekly = [for (var ago = 420; ago >= 315; ago -= 7) ago];
    final paused = [...weekly, 105, 98];
    final alone = rests([paused]);
    expect(
      alone,
      restSteps(
        strength('a', ago: paused),
        _span([strength('a', ago: paused)], Timeframe.all),
      ),
    );
    // One that went on fills the break.
    expect(
      rests([
        paused,
        [for (var ago = 420; ago >= 0; ago -= 7) ago],
      ]),
      isEmpty,
    );
    // One that began only afterwards takes nothing from it.
    expect(
      rests([
        paused,
        [105, 98],
      ]).where((step) => step < 60),
      [for (var step = 22; step < 60; step++) step],
    );
  });

  test('folds a long time without any workout', () {
    final list = [
      strength('a', ago: const [300, 290, 40, 2]),
    ];
    final trained = [for (final point in list.single.points) point.date];
    final span = WaveSpan(list, Timeframe.all, today, trained: trained);
    final fold = span.folds.single;

    expect(fold.to - fold.from, foldSteps);
    expect(span.stepOf(fold.rest.from), fold.from);
    expect(span.stepOf(fold.rest.to), fold.to);
    expect(span.breakOn(span.dayAt((fold.from + 5) / waveSteps)), isNotNull);
    expect(span.breakOn(span.today), isNull);
    expect(span.dayAt(1), span.today);
    expect(span.dayAt(0), span.from);
    // The line has the value of each side at the edges of the fold.
    final curve = waveCurve(list.single, span);
    expect(curve[fold.from.round()], closeTo(1.1, 0.001));
    expect(curve[fold.to.round()], closeTo(1.1, 0.001));
    expect(restSteps(list.single, span), contains(fold.from.round() + 1));
    expect(WaveSpan(list, Timeframe.all, today).folds, isEmpty);
  });
}
