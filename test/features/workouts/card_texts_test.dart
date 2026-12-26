import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/features/workouts/card_texts.dart';

({String sets, String weight}) _kg(List<SetEntry> sets) =>
    exerciseColumns(sets, WeightUnit.kg);

SetEntry _set(int reps, double kg) => SetEntry.strength(reps: reps, kg: kg);

void main() {
  test('every set the same', () {
    expect(_kg([_set(8, 62.5), _set(8, 62.5)]), (
      sets: '2 × 8',
      weight: '62.5 kg',
    ));
  });

  test('reps differ', () {
    expect(_kg([_set(8, 40), _set(7, 40)]), (
      sets: '8, 7 reps',
      weight: '40 kg',
    ));
  });

  test('weights differ', () {
    expect(_kg([_set(8, 40), _set(8, 42.5)]), (
      sets: '2 sets',
      weight: 'up to 42.5 kg',
    ));
  });

  test('no weight', () {
    expect(_kg([_set(8, 0), _set(8, 0)]), (sets: '2 × 8', weight: ''));
    expect(_kg([_set(8, 0)]), (sets: '8 reps', weight: ''));
  });

  test('cardio shows the planned time only', () {
    expect(_kg([const SetEntry.cardio(seconds: 600, level: 5)]), (
      sets: '10 min',
      weight: '',
    ));
  });

  test('pounds and no sets', () {
    expect(exerciseColumns([_set(8, 20)], WeightUnit.lb).weight, '44 lb');
    expect(_kg([]), (sets: '', weight: ''));
  });

  test('the range of an exercise that climbs', () {
    expect(
      exerciseColumns([_set(8, 80), _set(8, 80)], WeightUnit.kg, topReps: 12),
      (sets: '2 × 8 to 12', weight: '80 kg'),
    );
  });
}
