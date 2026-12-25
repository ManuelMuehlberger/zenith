import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/features/achievements/achievement_data.dart';
import 'package:zenith/ui/medals.dart';

import 'achievements_harness.dart';

void main() {
  test('each award has its medal and the ring its stripes', () {
    final data = AchievementData.read(sampleStores());

    final record = data.records.first;
    expect(record.count, greaterThan(1));
    expect(record.look, MedalLook.newBest(record.value, count: record.count));
    for (final award in data.weeks) {
      expect(award.look, MedalLook.weeks(award.target));
      expect(award.stripes, award.target);
    }
    for (final award in data.workouts) {
      expect(award.look, MedalLook.workouts(award.target));
      expect(award.stripes, award.target > 13 ? 40 : award.target);
    }
  });

  test('takes the first record of the latest three workouts', () {
    final data = AchievementData.read(sampleStores());

    expect(data.records.map((a) => a.caption), [
      'Front squat',
      'Barbell row',
      'Bench press',
    ]);
    expect(data.records.map((a) => a.when), [
      'Yesterday, up from 67.5 kg',
      'Saturday, up from 57.5 kg',
      'Wednesday 9 December, up from 57.5 kg',
    ]);
  });

  test('names the milestones', () {
    final data = AchievementData.read(sampleStores());

    expect(data.weeks.map((a) => a.title), [
      'Three weeks in a row',
      'Seven weeks in a row',
    ]);
    expect(data.workouts.map((a) => a.title).take(2), [
      'First workout',
      '10 workouts',
    ]);
    expect(data.workouts.first.when, 'Wednesday 19 August');
    expect(data.weeks.last.label, '7 weeks in a row, 3 of 7');
    expect(data.workouts.last.progress, 0.51);
  });

  test('weight added to a bodyweight exercise has no weight before', () {
    final data = AchievementData.read(oneRecord(before: 0, now: 10));

    expect(data.records.single.when, 'Friday');
  });

  test('a past year is named', () {
    final stores = oneRecord();
    bench(stores, DateTime(2025, 1, 6, 9), 40);

    final data = AchievementData.read(stores);

    expect(data.workouts.first.caption, '6 Jan 2025');
    expect(data.workouts.first.when, 'Monday 6 January 2025');
    // A record of the last days is named by its weekday alone.
    expect(data.records.first.when, startsWith('Friday'));
  });

  test('shows weights in pounds', () async {
    final stores = oneRecord();
    await stores.profile.save(const Profile(name: 'Alex', unit: WeightUnit.lb));

    final record = AchievementData.read(stores).records.single;

    expect(record.value, '132.5');
    expect(record.unit, 'lb');
    expect(record.when, 'Friday, up from 110 lb');
  });
}
