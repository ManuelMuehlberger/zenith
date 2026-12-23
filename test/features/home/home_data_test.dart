import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/features/home/home_data.dart';

import 'home_harness.dart';

void main() {
  test('the full history fills the deck, the tiles and the months', () {
    final data = HomeData.read(sample());
    expect(data.greeting, 'Hey, Alex');
    expect(data.initial, 'A');
    expect(data.weekText, '1 of 3 workouts this week');
    expect(data.deck.first.name, 'Push day');
    expect(data.deck.first.note, 'Chest and shoulders are rested');
    expect(data.deck.first.bar?.text, 'Bench press, 62.5 kg');
    expect(data.deck[1].note, 'Last trained on Saturday');
    expect(data.volume?.sets, 39);
    expect(data.volume?.muscleText, contains('Chest'));
    expect(data.award?.title, 'New best');
    expect(data.award?.label, 'New best, front squat 70 kg. Open achievements');
    expect(data.hasOlderMonths, isTrue);
  });

  test('a running workout leads the deck', () {
    final data = HomeData.read(sample(SampleVariant.running));
    final first = data.deck.first;
    expect(first.running, isTrue);
    expect(first.note, '5 of 13 sets done');
    expect(first.bar?.text, 'Bench press, 62.5 kg');
    expect(data.deck.where((w) => w.name == 'Push day'), hasLength(1));
    expect(data.deck[1].note, startsWith('Last trained'));
  });

  test('workouts never done list their exercises', () {
    final data = HomeData.read(sample(SampleVariant.firstDay));
    final first = data.deck.first;
    expect(first.note, isNull);
    expect(first.bar, isNull);
    expect(first.counts, '4 exercises, 13 sets');
    expect(data.volume, isNull);
    expect(data.award, isNull);
    expect(data.hasOlderMonths, isFalse);
  });

  test('a new profile has neither plans nor a deck', () {
    final data = HomeData.read(sample(SampleVariant.empty));
    expect(data.hasPlans, isFalse);
    expect(data.deck, isEmpty);
  });

  test('one week of history stays in this month', () {
    final data = HomeData.read(sample(SampleVariant.firstWeek));
    expect(data.hasOlderMonths, isFalse);
    expect(data.volume, isNotNull);
    expect(data.award, isNotNull);
  });

  test('without a recent record the latest milestone shows', () {
    final data = HomeData.read(SampleStores(now: () => DateTime(2027, 3, 1)));
    expect(data.award?.title, isNot('New best'));
    expect(data.award?.label, endsWith('. Open achievements'));
  });

  test('the name is cut to the first one and weights follow the unit', () {
    final stores = sample();
    stores.profile.save(
      const Profile(name: 'anna maria', unit: WeightUnit.lb, weeklyGoal: 1),
    );
    final data = HomeData.read(stores);
    expect(data.greeting, 'Hey, anna');
    expect(data.initial, 'A');
    expect(data.weekText, '1 of 1 workout this week');
    expect(data.deck.first.bar?.text, 'Bench press, 137.79 lb');
    expect(data.award?.unit, 'lb');
  });

  test('without a name the greeting stands alone', () {
    final stores = sample();
    stores.profile.save(const Profile(name: ''));
    expect(HomeData.read(stores).greeting, 'Hey');
    expect(HomeData.read(stores).initial, '');
  });
}
