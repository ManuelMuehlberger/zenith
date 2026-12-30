import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/dev/sample_data.dart';
import 'package:zenith/dev/sample_library_stores.dart';
import 'package:zenith/dev/sample_session_store.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/exercise.dart';
import 'package:zenith/domain/history.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/volume_focus.dart';
import 'package:zenith/features/home/home_data.dart';
import 'package:zenith/features/home/home_deck.dart';
import 'package:zenith/ui/awards.dart';
import 'package:zenith/ui/medals.dart';

import '../../helpers/gold.dart';
import 'home_harness.dart';

/// One bench press set a workout, on those days of December.
SampleStores oneExercise(List<num> kg, {required List<int> days}) {
  final stores = sample(SampleVariant.empty);
  final data = (stores.history as SampleHistoryStore).data;
  for (final (i, day) in days.indexed) {
    data.addWorkout(
      PastWorkout(
        id: 'w$i',
        name: 'Push day',
        style: CoverStyle.mosaic,
        color: CoverColor.orange,
        startedAt: DateTime(2026, 12, day, 9, i),
        minutes: 30,
        exercises: [
          PastExercise(
            id: 'e$i',
            exercise: const ExerciseInfo(
              id: 'bench-press',
              name: 'Bench press',
              kind: ExerciseKind.strength,
              equipment: Equipment.barbell,
            ),
            sets: [SetEntry.strength(reps: 8, kg: kg[i].toDouble())],
          ),
        ],
      ),
    );
  }
  return stores;
}

/// The new best of 1 December, and no medal still to come.
AchievementData lastOnly() {
  final stores = oneExercise([50, 60], days: [-10, 1]);
  final last = AchievementData.read(stores).newest!;
  return AchievementData(
    latest: const [],
    reached: {
      AwardKind.record: [last],
    },
    next: const {},
  );
}

void main() {
  test('the full history fills the deck, the tiles and the months', () {
    final data = HomeData.read(sample());
    expect(data.greeting, 'Hey, Alex');
    expect(data.initial, 'A');
    expect(data.weekText, '1 of 3 workouts this week');
    expect(data.deck.first.name, 'Push day');
    expect(data.deck.first.note, 'Chest and shoulders are rested');
    expect(data.deck.first.rows, [
      (name: 'Bench press', amount: '4 × 8'),
      (name: 'Overhead press', amount: '3 × 8'),
      (name: 'Incline dumbbell', amount: '3 × 10'),
    ]);
    expect(data.deck.first.footer, 'and 1 more, about 50 min');
    expect(data.deck[1].note, 'Last trained on Saturday');
    expect(data.volume?.reps, 377);
    expect(data.volume?.muscleText, contains('Chest'));
    // The latest day was a Leg day.
    expect(data.volume?.focus.view, VolumeView.legs);
    expect(data.volume?.subtitle, 'legs, 7 days');
    expect(
      data.volume?.label,
      'Volume, ${data.volume?.title} for legs in the last 7 days',
    );
    // Yesterday's body weight medal is the newest.
    expect(data.award?.heading, 'New medal');
    expect(data.award?.title, 'Your body weight');
    expect(data.award?.subtitle, '80 kg, yesterday');
    expect(
      data.award?.label,
      'New medal, Your body weight, 80 kg, yesterday. Open achievements',
    );
    expect(data.hasOlderMonths, isTrue);
  });

  test('a running workout leads the deck', () {
    final data = HomeData.read(sample(SampleVariant.running));
    final first = data.deck.first;
    expect(first.action, DeckAction.resume);
    expect(first.name, 'Overhead press');
    expect(first.rows.first.amount, endsWith(' sets'));
    expect(first.rows, hasLength(3));
    // Its plan is not suggested as well.
    expect(data.deck.where((w) => w.name == 'Push day'), isEmpty);
    expect(data.deck[1].note, startsWith('Last trained'));
  });

  test('workouts never done list their exercises without a note', () {
    final data = HomeData.read(sample(SampleVariant.firstDay));
    final first = data.deck.first;
    expect(first.note, isNull);
    expect(first.rows, hasLength(3));
    expect(first.footer, 'and 1 more, about 50 min');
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

  test('months without a new medal show the next one', () {
    final data = HomeData.read(SampleStores(now: () => DateTime(2027, 3, 1)));
    expect(data.award?.heading, 'Next medal');
    expect(data.award?.label, endsWith('. Open achievements'));
  });

  test('the name is cut to the first one and the medal follows the unit', () {
    final stores = sample();
    stores.profile.save(
      const Profile(name: 'anna maria', unit: WeightUnit.lb, weeklyGoal: 1),
    );
    final data = HomeData.read(stores);
    expect(data.greeting, 'Hey, anna');
    expect(data.initial, 'A');
    expect(data.weekText, '1 of 1 workout this week');
    expect(data.award?.subtitle, contains('lb'));
  });

  group('after a break', () {
    /// The sample data with the clock [days] after its last workout.
    SampleStores later(int days, {String? name}) {
      final last = sample().history.workouts.first.startedAt;
      final stores = SampleStores(
        now: () => DateTime(last.year, last.month, last.day + days, 9),
      );
      if (name != null) {
        stores.profile.save(stores.profile.profile!.copyWith(name: name));
      }
      return stores;
    }

    test('28 days on Home says how long it has been', () {
      final data = HomeData.read(later(28));
      expect(data.greeting, 'Welcome back, Alex');
      expect(data.weekText, 'You last worked out 4 weeks ago');
    });

    test('before that the week stands', () {
      final data = HomeData.read(later(27));
      expect(data.greeting, 'Hey, Alex');
      expect(data.weekText, endsWith('this week'));
    });

    test('without a name too', () {
      expect(HomeData.read(later(121, name: '')).greeting, 'Welcome back');
    });

    test('a running workout ends it', () async {
      final stores = later(121);
      await stores.session.startEmpty();
      expect(HomeData.read(stores).greeting, 'Hey, Alex');
    });

    test('never without a finished workout', () {
      final stores = SampleStores(
        variant: SampleVariant.empty,
        now: () => DateTime(2030),
      );
      expect(HomeData.read(stores).greeting, startsWith('Hey'));
    });
  });

  test('without a name the greeting stands alone', () {
    final stores = sample();
    stores.profile.save(const Profile(name: ''));
    expect(HomeData.read(stores).greeting, 'Hey');
    expect(HomeData.read(stores).initial, '');
  });

  HomeAward? awardOf(SampleStores stores) => HomeData.read(stores).award;

  test('a new best of today is named with its weight', () {
    final stores = oneExercise([50, 60], days: [1, 22]);

    final award = awardOf(stores)!;

    expect(
      (award.heading, award.title, award.subtitle),
      ('New best', 'Bench press', '60 kg, today'),
    );
    expect(award.look, MedalLook.newBest('60', count: 1));
  });

  // 2 December is 20 days before the clock of the tests, 1 December 21.
  test('the latest medal is the one Achievements calls newest', () {
    final stores = oneExercise([50, 60], days: [-10, 2]);

    final award = awardOf(stores)!;
    final newest = AchievementData.read(stores).newest!;

    expect(
      (award.heading, award.title, award.subtitle),
      ('Latest medal', 'Bench press', '60 kg, Wed 2 Dec'),
    );
    expect((award.title, award.subtitle), (newest.title, newest.line));
    expect(award.look, newest.look);
  });

  test('after 21 days the next medal takes its place', () {
    final stores = oneExercise([50, 60], days: [-10, 1]);

    final award = awardOf(stores)!;

    expect(award.heading, 'Next medal');
    expect(award.look, isNull);
    expect(award.title, award.open!.title);
    expect(
      award.label,
      'Next medal, ${award.title}, ${award.subtitle}. Open achievements',
    );
  });

  test('a close next medal waits for the 21 days too', () {
    // 23 workouts, 2 to go to 25.
    final stores = oneExercise(
      List.filled(23, 50),
      days: [
        for (var day = 1; day <= 19; day++) day,
        for (var day = 1; day <= 4; day++) day,
      ],
    );

    expect(awardOf(stores)!.heading, isNot('Next medal'));
  });

  test('the next medal is the one furthest along, with what is left', () {
    // 24 of 25 workouts, the last one on 1 December.
    final stores = oneExercise(List.filled(24, 50), days: List.filled(24, 1));

    final award = awardOf(stores)!;

    expect(
      (award.heading, award.title, award.subtitle),
      ('Next medal', '25 workouts', '1 to go'),
    );
    expect(award.open!.value, '25');
  });

  test('with nothing left to reach the last medal stays', () {
    final data = lastOnly();

    final award = medalTile(data, DateTime(2027, 6))!;

    expect((award.heading, award.title), ('Latest medal', 'Bench press'));
  });

  test('a medal dated after today counts as new', () {
    final award = medalTile(lastOnly(), DateTime(2026, 11))!;

    expect(award.heading, 'New best');
  });

  test('without any medal there is no tile', () {
    const data = AchievementData(latest: [], reached: {}, next: {});

    expect(medalTile(data, DateTime(2026, 12, 22)), isNull);
  });

  test('the 50th workout is gold for a week, a full year instead of it', () {
    HomeData read(void Function(SampleData data) change) {
      final stores = SampleStores(now: () => DateTime(2026, 12, 22, 18));
      change((stores.session as SampleSessionStore).data);
      return HomeData.read(stores);
    }

    final gold = read(fiftyWorkouts).goldDay!;
    expect((gold.day, gold.title), (fiftiethDay, '50 workouts'));
    expect(gold.look, isNotNull);
    expect(
      read((d) => fiftyWorkouts(d, day: DateTime(2026, 12, 15))).goldDay,
      isNull,
    );

    final year = read(yearToday);
    expect(year.year, 1);
    expect(year.weekText, startsWith('One year today, '));
    expect(year.goldDay, isNull);
    expect(
      read((d) => yearToday(d, years: 2)).weekText,
      startsWith('2 years today, '),
    );
  });
}
