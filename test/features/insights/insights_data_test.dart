import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/profile.dart';

import 'insights_harness.dart';

void main() {
  test('reads the rated workouts for All only', () {
    final all = read(Timeframe.all);

    expect(all.moods, isNotEmpty);
    expect(all.moods.first.at.isBefore(all.moods.last.at), isTrue);
    expect(all.firstWorkout!.isAfter(all.moods.first.at), isFalse);
    expect(read(Timeframe.weeks4).moods, isEmpty);
  });

  test('reads the last 7 days of the sample history', () {
    final data = read();

    expect(data.workouts.map((w) => w.name), [
      'Push day',
      'Pull day',
      'Leg day',
    ]);
    expect(data.minutes, 166);
    expect(data.topGain, (name: 'Lat pulldown', change: '+2.5 kg'));
    expect(data.dots.weeks, isEmpty);
    expect(data.firstWeek, isFalse);
    expect(data.trainedStrength, isTrue);
    expect(data.unit, WeightUnit.kg);
  });

  test('reads 4 weeks', () {
    final data = read(Timeframe.weeks4);

    expect(data.workouts, hasLength(11));
    expect(data.averageMinutes, 55);
    expect(data.lessTrained, [Muscle.chest]);
    expect(data.topGain, isNull);
    expect(data.recentStrength.first.date, DateTime(2026, 11, 24));
    expect(data.recentStrength.last, data.strength.together.last);
  });

  test('reads 6 months with a count for each calendar week', () {
    final data = read(Timeframe.months6);

    expect((data.dots.workouts, data.dots.perWeek), (51, 2.8));
    expect(data.dots.weeks, hasLength(19));
    expect(data.dots.weeks.fold(0, (a, b) => a + b), 51);
    expect(data.dots.weeks.last, 1);
    expect(data.recentWeights.first.date, data.weight.changeSince);
  });

  test('keeps to 7 days while there is not a week of history', () {
    final first = read(
      Timeframe.months6,
      sampleStores(SampleVariant.firstWeek),
    );
    final empty = read(Timeframe.weeks4, sampleStores(SampleVariant.empty));

    expect(first.frame, Timeframe.days7);
    expect(first.firstWeek, isTrue);
    expect(first.topGain, isNull);
    expect(empty.frame, Timeframe.days7);
    expect(empty.hasHistory, isFalse);
    expect(empty.firstWeek, isFalse);
  });

  test('has nothing recent after weeks without a workout', () {
    final data = read(
      Timeframe.days7,
      sampleStores(SampleVariant.full, DateTime(2027, 3, 1)),
    );

    expect(data.workouts, isEmpty);
    expect(data.averageMinutes, 0);
    expect(data.topGain, isNull);
    expect(data.trainedStrength, isFalse);
  });

  test('shows 26 weeks of dots at most', () {
    final data = read(
      Timeframe.months6,
      sampleStores(SampleVariant.full, DateTime(2027, 6, 1)),
    );

    expect(data.dots.weeks, hasLength(26));
  });

  test('names no step between two weights that look the same', () {
    final stores = sampleStores();
    final insights = _SameLooking(stores.insights);

    final data = read(Timeframe.days7, withInsights(stores, insights));

    expect(data.topGain, isNull);
  });

  test('writes the largest step in pounds', () async {
    final stores = sampleStores();
    await useLb(stores);

    // 115.5 lb and then 121.5 lb, as both are written.
    expect(read(Timeframe.days7, stores).topGain?.change, '+6 lb');
  });

  test('All is offered in the first week, the longer spans are not', () {
    final stores = sampleStores(SampleVariant.firstWeek);

    expect(read(Timeframe.all, stores).frame, Timeframe.all);
    expect(read(Timeframe.months6, stores).frame, Timeframe.days7);
    expect(
      read(Timeframe.all, sampleStores(SampleVariant.empty)).frame,
      Timeframe.days7,
    );
  });
}

/// Every exercise went from 60 to 60.05 kg with the same repetitions.
class _SameLooking extends FakeInsights {
  _SameLooking(super.real);

  @override
  ExerciseReport exercise(String exerciseId, Timeframe frame) {
    final report = super.exercise(exerciseId, frame);
    ExerciseSession session(double kg) => ExerciseSession(
      workout: report.sessions.last.workout,
      sets: const [],
      best: SetEntry.strength(reps: 8, kg: kg),
      oneRepMaxKg: kg,
      inFrame: true,
    );
    return ExerciseReport(
      exercise: report.exercise,
      sessions: [session(60), session(60.05)],
    );
  }
}
