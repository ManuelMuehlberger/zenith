import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/data/exercise_search.dart';
import 'package:zenith/dev/sample_stores.dart';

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
}
