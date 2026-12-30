import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/data/exercise_search.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/exercise.dart';

import '../helpers/bundled_slugs.dart';

void main() {
  final all = SampleStores().exercises.all;
  List<String> names(String text) => [
    for (final exercise in searchExercises(all, text)) exercise.name,
  ];

  test('without a text the order stays', () {
    expect(searchExercises(all, '  '), all);
  });

  test('parts of words, names that start with it first', () {
    expect(names('press').length, greaterThan(2));
    expect(names('leg').first, 'Leg press');
    expect(names('dead rom'), ['Romanian deadlift']);
  });

  test('small typing mistakes', () {
    for (final typed in ['sqaut', 'squatt', 'sqat', 'sqyat']) {
      expect(names(typed), contains('Front squat'), reason: typed);
    }
  });

  test('nothing found', () {
    expect(names('zercher'), isEmpty);
    expect(names('xy'), isEmpty);
  });

  group('on the whole list', () {
    final list = bundledExercises();
    List<String> found(String text) => [
      for (final exercise in searchExercises(list, text)) exercise.name,
    ];

    for (final (typed, first) in const [
      ('rdl', 'Romanian Deadlift'),
      ('db rdl', 'Dumbbell Romanian Deadlift'),
      ('OHP', 'Overhead Press'),
      ('bss', 'Bulgarian Split Squat'),
      ('military press', 'Overhead Press'),
      ('skull', 'Barbell Lying Triceps Extension'),
      ('pullup', 'Pull-Up'),
      ('pull ups', 'Pull-Up'),
      ('hammer curls', 'Hammer Curl'),
      ('bicep curl dumbbell', 'Dumbbell Curl'),
      ('butterfly', 'Machine Chest Fly'),
      ('cycling', 'Stationary Bike'),
    ]) {
      test('"$typed" finds $first', () => expect(found(typed).first, first));
    }

    test('a muscle comes after the names', () {
      final back = found('back');
      expect(back.first, 'Back Extension');
      expect(back, contains('Pull-Up'));
    });

    test('a short form is no part of other words', () {
      expect(found('abs'), isNot(contains('Cable Chest Press')));
    });

    test('an own exercise can have the short form as its name', () {
      const own = ExerciseInfo(
        id: 'custom-exercise-1',
        name: 'RDL with chains',
        kind: ExerciseKind.strength,
        equipment: Equipment.barbell,
        isOwn: true,
      );
      expect(searchExercises([own], 'rdl'), [own]);
    });
  });
}
