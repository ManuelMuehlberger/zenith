import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/dev/sample_data.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/cover.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/set_kind.dart';
import 'package:zenith/features/home/home_deck.dart';
import 'package:zenith/ui/card_art/next_set.dart';

import 'home_harness.dart';

/// Stores whose history has a workout at each of [times], oldest first.
Future<SampleStores> _trained(List<DateTime> times, {int goal = 3}) async {
  final stores = sample();
  await stores.profile.save(stores.profile.profile!.copyWith(weeklyGoal: goal));
  stores.data
    ..history.clear()
    ..history.addAll([
      for (final (i, time) in times.indexed.toList().reversed)
        workoutAt(time, id: 'w$i', name: 'Push day'),
    ]);
  return stores;
}

List<DeckWorkout> _deckOf(SampleStores stores) =>
    readDeck(stores, DateTime(today.year, today.month, today.day));

DateTime _at(int day, [int hour = 9]) => DateTime(2026, 12, day, hour);

void main() {
  test('usually the first card is a suggestion with its whole cover', () {
    final first = _deckOf(sample()).first;
    expect(first.moment, isNull);
    expect(first.action, DeckAction.start);
    expect(first.plan, isNotNull);
    expect(first.note, 'Chest and shoulders are rested');
  });

  test('without a history there is no moment', () {
    for (final card in _deckOf(sample(SampleVariant.firstDay))) {
      expect(card.moment, isNull);
    }
    expect(_deckOf(sample(SampleVariant.empty)), isEmpty);
  });

  test('one workout to go shows the covers of the week', () async {
    final deck = _deckOf(await _trained([_at(21), _at(21, 18)]));
    expect(deck.first.action, DeckAction.start);
    expect(deck.first.note, 'One more makes 3 of 3 this week');
    final moment = deck.first.moment! as WeekMoment;
    expect(moment.covers, hasLength(2));
    expect(moment.open, isTrue);
    // Only the first card has a moment.
    expect(deck.skip(1).map((card) => card.moment).nonNulls, isEmpty);

    final one = await _trained([_at(19)], goal: 1);
    expect(_deckOf(one).first.moment, isNull);
  });

  test('today it is done, and the next one still says why', () async {
    final deck = _deckOf(await _trained([_at(16), _at(22)]));
    expect(deck.first.moment, isA<DoneMoment>());
    expect(deck.first.name, 'Done for today');
    expect(deck.first.note, 'Push day, 12 sets in 40 min');
    expect((deck.first.action, deck.first.pastId), (DeckAction.past, 'w1'));
    expect(deck.first.rows, isEmpty);
    expect(deck[1].action, DeckAction.start);
    expect(deck[1].moment, isNull);
  });

  test('a plan done today leaves the suggestions', () async {
    final stores = await _trained([]);
    final plans = _deckOf(stores).map((card) => card.plan!.id).toList();
    stores.data.history.add(workoutAt(_at(22), planId: plans.first));
    final deck = _deckOf(stores);
    expect(deck.first.action, DeckAction.past);
    expect(deck.skip(1).map((card) => card.plan?.id), plans.skip(1));

    // The same when it completes the week, or was the first of two.
    stores.data.history.addAll([
      workoutAt(_at(21)),
      workoutAt(_at(22, 17), planId: plans[1]),
    ]);
    final week = _deckOf(stores);
    expect(week.first.action, DeckAction.week);
    expect(week.skip(1).map((card) => card.plan?.id), plans.skip(2));
  });

  test('the workout that reaches the goal completes the week', () async {
    final days = [_at(16), _at(21), _at(21, 18), _at(22)];
    final first = _deckOf(await _trained(days)).first;
    expect(first.name, 'Week complete');
    expect(first.note, '3 of 3 workouts');
    expect(first.action, DeckAction.week);
    final moment = first.moment! as WeekMoment;
    expect((moment.covers.length, moment.open), (3, false));

    // One more on that day is simply done.
    final more = _deckOf(await _trained([...days, _at(22, 17)])).first;
    expect(more.name, 'Done for today');
    // A goal of one is reached with every workout.
    expect(
      _deckOf(await _trained([_at(22)], goal: 1)).first.name,
      'Done for today',
    );
  });

  test('from ten days without a workout on it starts again', () async {
    final after = _deckOf(await _trained([_at(12)])).first;
    expect(after.moment, isA<ReturnMoment>());
    expect(after.note, 'Start again, about 50 min');
    expect(_deckOf(await _trained([_at(13)])).first.moment, isNull);
  });

  group('while a workout runs', () {
    test('its next set is up, with the rest before it', () {
      final stores = sample(SampleVariant.running);
      final first = _deckOf(stores).first;
      expect(first.name, 'Overhead press');
      expect(first.note, 'Set 2 of 3, 40 kg × 7');
      expect(first.action, DeckAction.resume);
      final moment = first.moment! as NextSetMoment;
      expect(
        moment.next,
        const NextSet(family: CoverFamily.shoulders, done: 1, sets: 3),
      );
      expect(moment.rest, isNotNull);

      stores.session.skipRest();
      expect((_deckOf(stores).first.moment! as NextSetMoment).rest, isNull);
    });

    test('during a break it is the one with the break', () async {
      final stores = sample(SampleVariant.running);
      final session = stores.session;
      await session.selectExercise(session.current!.exercises[2].id);

      expect(_deckOf(stores).first.name, 'Overhead press');
      session.skipRest();
      expect(_deckOf(stores).first.name, 'Incline dumbbell');
    });

    test('changed values and a single set of cardio are named', () async {
      final stores = sample(SampleVariant.running);
      final press = stores.session.current!.exercises[1];
      stores.session.keepDraft(
        press.sets[1],
        const SetEntry.strength(reps: 6, kg: 42.5),
      );
      expect(_deckOf(stores).first.note, 'Set 2 of 3, 42.5 kg × 6');

      final other = sample();
      final cardio = other.exercises.all.firstWhere(
        (exercise) => exercise.kind.name == 'cardio',
      );
      await other.session.startEmpty();
      await other.session.addExercise(cardio);
      final first = _deckOf(other).first;
      expect(first.name, cardio.name);
      expect(first.note, endsWith(' min'));
      expect(first.note, isNot(contains('of')));
    });

    test('a warm-up says so and is no piece of the picture', () async {
      final stores = sample();
      await stores.session.start(stores.plans.plans.first);
      final exercise = stores.session.current!.exercises.first;
      final sets = exercise.sets;
      expect(sets.length, 4);
      await stores.session.setKind(exercise.id, sets[0].id, SetKind.warmUp);
      await stores.session.setKind(exercise.id, sets[3].id, SetKind.windDown);

      final notes = <String>[];
      final pieces = <(int, int)>[];
      for (final set in stores.session.current!.exercises.first.sets) {
        final first = _deckOf(stores).first;
        notes.add(first.note!.split(',').first);
        final next = (first.moment! as NextSetMoment).next;
        pieces.add((next.done, next.sets));
        await stores.session.logSet(exercise.id, set.planned);
      }
      expect(notes, ['Warm-up', 'Set 1 of 2', 'Set 2 of 2', 'Wind-down']);
      expect(pieces, [(0, 3), (0, 3), (1, 3), (2, 3)]);
    });

    test('warm-ups alone still have a picture', () async {
      final stores = sample();
      await stores.session.start(stores.plans.plans.first);
      final exercise = stores.session.current!.exercises.first;
      for (final set in exercise.sets) {
        await stores.session.setKind(exercise.id, set.id, SetKind.warmUp);
      }
      await stores.session.logSet(exercise.id, exercise.sets.first.planned);
      final next = (_deckOf(stores).first.moment! as NextSetMoment).next;
      expect((next.done, next.sets), (0, 1));
    });

    test('with all sets done it is the whole cover again', () async {
      final stores = sample(SampleVariant.running);
      final SampleData data = stores.data;
      for (final exercise in data.running!.exercises) {
        for (final set in exercise.sets) {
          if (set.logged == null) {
            await stores.session.logSet(exercise.id, set.planned);
          }
        }
      }
      final first = _deckOf(stores).first;
      expect(first.name, 'Push day');
      expect(first.note, 'All 13 sets done');
      expect(first.moment, isNull);
      expect(first.rows, isEmpty);
    });

    test('it stays the same card from set to set', () async {
      final stores = sample();
      final suggested = _deckOf(stores).first.identity;
      await stores.session.start(stores.plans.plans.first);
      final running = _deckOf(stores).first.identity;
      expect(running, isNot(suggested));

      final open = stores.session.current!;
      final exercise = open.exercises.first;
      await stores.session.logSet(exercise.id, exercise.sets.first.planned);
      expect(_deckOf(stores).first.identity, running);
    });

    test('an empty workout has only its name', () async {
      final stores = sample();
      await stores.session.startEmpty();
      final first = _deckOf(stores).first;
      expect((first.note, first.moment), (null, null));
      expect(first.action, DeckAction.resume);
    });
  });
}
