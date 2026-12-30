import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/dev/sample_session_store.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/wording.dart';

import '../helpers/gold.dart';

final expected =
    jsonDecode(
          File('docs/design/data/expected_insights.json').readAsStringSync(),
        )
        as Map<String, dynamic>;

void main() {
  final insights = SampleStores().insights;

  test('has the rings of the sample week', () {
    final rings = insights.rings();

    expect(rings.muscles, hasLength(Muscle.values.length));
    expect(rings.exercises, isNotEmpty);
    expect(rings.isFirst, isFalse);
  });

  // The sheet with the expected numbers has the three spans of blocks only.
  for (final frame in Timeframe.values.where((f) => f != Timeframe.all)) {
    final numbers = expected['frames'][frame.short] as Map<String, dynamic>;

    test('volume of ${frame.label} is the expected one', () {
      for (final unit in VolumeUnit.values) {
        final suffix = unit == VolumeUnit.reps ? 'Reps' : 'Kg';
        final report = insights.volume(frame, unit: unit);
        final values = numbers['volume$suffix'] as Map<String, dynamic>;

        expect(report.total.value, closeTo(values['All'] as num, .01));
        for (final muscle in Muscle.values) {
          final amount = report.byMuscle[muscle]!;
          final usual = numbers['usual$suffix']?[muscle.label] as List?;

          expect(amount.value, closeTo(values[muscle.label] as num, .01));
          expect([
            amount.usual?.low,
            amount.usual?.high,
          ], usual ?? [null, null]);
        }
      }
    });

    test('strength of ${frame.label} is the expected one', () {
      final report = insights.strength(frame);

      expect(
        report.gainPercent,
        closeTo(numbers['strengthGainPercent']['All'] as num, .01),
      );
      for (final known in numbers['exercises'] as List) {
        final strength = report.exercises.firstWhere(
          (e) => e.exercise.name == known['name'],
        );

        expect(strength.fromKg, closeTo(known['from'] as num, .01));
        expect(strength.toKg, closeTo(known['to'] as num, .01));
        expect(strength.gainPercent, closeTo(known['gainPercent'] as num, .01));
      }
    });
  }

  test('verdicts and gains by muscle', () {
    final volume = insights.volume(Timeframe.weeks4);
    final back = insights.strength(Timeframe.weeks4, muscle: Muscle.back);

    expect(volume.byMuscle[Muscle.chest]!.verdict, UsualVerdict.less);
    expect(volume.byMuscle[Muscle.back]!.verdict, UsualVerdict.more);
    expect(volume.total.verdict, UsualVerdict.usual);
    expect(back.gainPercent!.round(), 14);
  });

  test('a muscle filters and marks helping exercises', () {
    final report = insights.volume(Timeframe.days7, muscle: Muscle.biceps);

    expect(report.total.value, 66);
    expect(report.exercises.where((e) => e.helps), hasLength(2));
    expect(report.blocks.last.value, 66);
    expect(report.blocks.where((b) => b.inFrame), hasLength(1));
  });

  test('a single block can be picked', () {
    final report = insights.volume(Timeframe.months6, block: 8);

    expect(report.total.value, 298);
    expect(report.blocks, hasLength(26));
  });

  test('totals, body weight and the week', () {
    final time = insights.workoutTime();
    final weight = insights.bodyWeight(Timeframe.months6);

    expect(
      (time.totalWorkouts, time.perWeek, time.averageMinutes),
      (51, 2.8, 54),
    );
    expect(time.minutesByWeek, hasLength(13));
    expect(time.averageByName.keys, hasLength(3));
    expect(weight.changeKg, closeTo(1.6, .001));
    expect(insights.doneThisWeek, 1);
  });

  test('the first suggestion says which muscles are rested', () {
    final suggestions = insights.suggestions();

    expect(suggestions.map((s) => s.plan.name), [
      'Push day',
      'Pull day',
      'Leg day',
    ]);
    expect(suggestions.first.restedMuscles, [Muscle.chest, Muscle.shoulders]);
    expect(suggestions[1].restedMuscles, isEmpty);
  });

  test('nothing gives empty reports', () {
    final empty = SampleStores(variant: SampleVariant.empty).insights;

    expect(empty.workoutTime().totalWorkouts, 0);
    expect(empty.achievements().records, isEmpty);
    expect(empty.strength(Timeframe.days7).gainPercent, isNull);
    expect(empty.doneThisWeek, 0);
  });

  test('a finished workout is summed up', () {
    final stores = SampleStores();
    final summary = stores.insights.summary(stores.history.workouts.last);

    expect(summary.changes.every((change) => change.isFirstTime), isTrue);
    expect(summary.newBests, isEmpty);
    expect(summary.comparedWith, isNull);
  });

  test('sums up in the unit of the profile', () async {
    final stores = SampleStores();
    await stores.profile.save(const Profile(name: 'Alex', unit: WeightUnit.lb));
    final workout = stores.history.workouts.first;

    final change = stores.insights.summary(workout).changes.first;

    expect(changeText(change, WeightUnit.lb), endsWith(' lb'));
    expect(stores.insights.achievements().records, isNotEmpty);
  });

  test('achievements show the reached and the next open ones', () {
    final report = insights.achievements();

    expect(report.records, isNotEmpty);
    expect(report.workouts.map((m) => m.target), [1, 10, 25, 50, 100]);
    expect(report.workouts.last.reachedOn, isNull);
    expect(report.weeksInARow.first.reachedOn, isNotNull);
    expect(report.timesBodyWeight.length, greaterThan(1));
    expect(report.weightLifted.last.reachedOn, isNull);
    expect(insights.goldMoments().map((m) => m.kind), isNotEmpty);
  });

  test('an exercise has its sessions, gain and best', () {
    final report = insights.exercise('bench-press', Timeframe.weeks4);
    final unused = insights.exercise('plank', Timeframe.weeks4);

    expect(report.sessions, hasLength(17));
    expect(report.bestKg, 60);
    expect(report.gainKg, greaterThan(0));
    expect(unused.sessions, isEmpty);
    expect(unused.bestKg, isNull);
    // Only pull-ups and dips count the body weight of the sample.
    expect(report.withBody, isFalse);
    expect(
      insights.strength(Timeframe.weeks4).exercises.any((e) => e.withBody),
      isFalse,
    );
  });

  test('knows every time of a workout of the sample', () {
    final progress = insights.workoutProgress('push-day')!;

    expect(progress.name, 'Push day');
    expect(progress.times, hasLength(17));
    expect(insights.workoutProgress('nothing'), isNull);
  });

  test('a summary counts the body weight of the sample', () {
    final stores = SampleStores(now: () => DateTime(2026, 12, 22, 18));
    final workout = stores.history.workouts.firstWhere(
      (w) => w.startedAt.month == 12 && w.startedAt.day == 21,
    );

    expect(
      stores.insights.summary(workout).milestones.timesBodyWeight,
      isNotEmpty,
    );
  });

  test('the best of an exercise is from the saved workouts', () {
    final id = SampleStores().exercises.all
        .firstWhere((e) => e.name == 'Bench press')
        .id;

    expect(insights.bestOf(id)!.kg, greaterThan(0));
    expect(insights.bestOf('never'), isNull);
  });

  test('finds the great jump of the running workout', () {
    final stores = SampleStores(
      variant: SampleVariant.running,
      now: () => DateTime(2026, 12, 22, 18),
    );
    greatJump((stores.session as SampleSessionStore).data);

    final jump = stores.insights.jumpOf(stores.session.preview())!;

    expect(jump.moment.exercise!.name, 'Front squat');
  });

  test('a part narrows the volume of its muscle', () {
    final lats = insights.volume(
      Timeframe.days7,
      muscle: Muscle.back,
      part: MusclePart.lats,
    );

    expect(lats.part, MusclePart.lats);
    expect(lats.total.value, lats.byPart[MusclePart.lats]!.value);
  });
}
