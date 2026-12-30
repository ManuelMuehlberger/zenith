import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/ui/awards.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/profile.dart';

import '../../features/achievements/achievements_harness.dart';

Future<void> _inPounds(SampleStores stores) =>
    stores.profile.save(const Profile(name: 'Alex', unit: WeightUnit.lb));

void main() {
  test('only the kind that needs it says more below its title', () {
    expect(AwardKind.bodyWeight.title, 'Lifts and your body weight');
    expect(
      [for (final kind in AwardKind.values) ?kind.note],
      ['Your heaviest lift, compared with what you weigh'],
    );
  });

  test('the medal of a best that is not saved counts from its own day', () {
    final stores = sampleStores();
    final plank = stores.exercises.all.firstWhere((e) => e.name == 'Plank');
    final award = AchievementData.recordOf(
      stores,
      NewBest(
        exercise: plank,
        kg: 20,
        previousKg: 15,
        date: stores.now(),
        count: 1,
      ),
    );

    expect(award.about, '1 new best since December');
    expect((award.big, award.gain), ('+20 kg', '+5 kg'));
  });

  test('a card shows the latest new bests or the last two and the next', () {
    final data = AchievementData.read(sampleStores());

    expect(data.onCard(AwardKind.record).map((a) => a.caption), [
      'Front squat',
      'Romanian deadlift',
      'Barbell row',
    ]);
    expect(data.onCard(AwardKind.workouts).map((a) => a.caption), [
      '14 Oct',
      '19 Dec',
      '51 of 100',
    ]);
    expect(data.more(AwardKind.workouts), 4);
    expect(data.more(AwardKind.weeks), isNull);
    expect(data.reached(AwardKind.record).length, data.more(AwardKind.record));
    expect(data.next(AwardKind.record), isNull);
  });

  test('only an open medal says what is left to it', () {
    final data = AchievementData.read(sampleStores());

    final next = data.next(AwardKind.workouts)!;
    final current = int.parse(next.caption.split(' ').first);
    expect(next.toGo, '${int.parse(next.value) - current} to go');
    expect(data.newest!.toGo, isEmpty);
    expect(data.next(AwardKind.lifted)!.toGo, endsWith(' tonnes to go'));
  });

  test('of one day the rarest medal is the newest', () {
    final newest = AchievementData.read(sampleStores()).newest!;

    expect(newest.kind, AwardKind.bodyWeight);
    expect(
      (newest.title, newest.line),
      ('Your body weight', '80 kg, yesterday'),
    );
  });

  test('on its day the first workout is the newest', () {
    final stores = sampleStores(SampleVariant.empty);
    stores.profile.saveBodyWeight(76.8).ignore();
    bench(stores, sampleDay, 42.5);

    final data = AchievementData.read(stores);
    expect(data.reached(AwardKind.bodyWeight), hasLength(1));
    expect(data.newest!.title, 'First workout');

    // A later day has its own.
    bench(stores, DateTime(2026, 12, 20, 9), 40);
    expect(
      AchievementData.read(stores).newest!.kind,
      isNot(AwardKind.workouts),
    );
  });

  test('a new best says what it added and what was before', () {
    final record = AchievementData.read(oneRecord()).latest.single;

    expect(record.big, '60 kg');
    expect(record.gain, '+10 kg');
    expect(record.about, '1 new best since December');
    expect(record.before!.number, '50');
    expect(record.label, 'Bench press, new best, 18 Dec');
  });

  test('weight added to a bodyweight exercise has no medal before', () {
    final data = AchievementData.read(oneRecord(before: 0, now: 10));

    expect(data.latest.single.before, isNull);
  });

  test('only the newest of an exercise counts up to now', () {
    final stores = oneRecord();
    bench(stores, DateTime(2026, 12, 20, 9), 65);

    final data = AchievementData.read(stores);

    expect(data.latest, hasLength(1));
    expect(data.reached(AwardKind.record).map((a) => a.about), [
      '2 new bests since December',
      'New best number 1',
    ]);
  });

  test('nothing reached leaves only the open ones', () {
    final data = AchievementData.read(sampleStores(SampleVariant.empty));

    expect(data.newest, isNull);
    expect(data.onCard(AwardKind.record), isEmpty);
    expect(data.next(AwardKind.lifted)!.caption, '0 of 10');
    final bodyWeight = data.next(AwardKind.bodyWeight)!;
    expect(bodyWeight.caption, 'Needs your weight');
    expect(bodyWeight.needsWeight, isTrue);
  });

  test('the weeks in a row say since when and the goal', () {
    final weeks = AchievementData.read(sampleStores()).reached(AwardKind.weeks);

    expect(weeks.single.title, '3 weeks in a row');
    expect(weeks.single.about, '3 workouts or more each week');
    expect(weeks.single.under, '30 Nov to 20 Dec');
  });

  test('tonnes in kg, the same weights written in pounds', () async {
    final stores = sampleStores();
    var lifted = AchievementData.read(stores).onCard(AwardKind.lifted);
    expect(lifted.map((a) => a.title), [
      '50 tonnes',
      '100 tonnes',
      '250 tonnes',
    ]);

    await _inPounds(stores);
    lifted = AchievementData.read(stores).onCard(AwardKind.lifted);

    expect(lifted.first.title, '110,231 lb');
    expect(lifted.first.value, '110k');
    expect(lifted.last.caption, endsWith('of 551,156'));
  });

  test('shows weights in pounds', () async {
    final stores = oneRecord();
    await _inPounds(stores);

    final record = AchievementData.read(stores).latest.single;

    expect((record.value, record.unit), ('132.5', 'lb'));
    expect(record.gain, '+22.5 lb');
  });

  test('the medals of one workout come rarest first, new bests aside', () {
    final stores = sampleStores();
    List<Award> of(int day) => AchievementData.reachedBy(
      stores,
      stores.insights
          .summary(
            stores.history.workouts.firstWhere(
              (w) => w.startedAt.month == 12 && w.startedAt.day == day,
            ),
          )
          .milestones,
    );

    final body = of(21).single;
    expect(body.title, 'Your body weight');
    expect(body.exerciseId, isNotNull);
    expect(of(19).map((a) => a.title), contains('50 workouts'));
    expect(of(16), isEmpty);
  });
}
