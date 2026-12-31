import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/sync/amounts.dart';
import 'package:zenith/services/sync/phone_parts.dart';
import 'package:zenith/services/sync/sync_schema.dart';

void main() {
  /// A phone with one workout and one plan of [sets] sets in two exercises.
  PhoneParts phone({
    int sets = 4,
    int done = 1,
    double? kg = 60,
    bool hasEntries = true,
    int status = 2,
    bool hasWeight = true,
  }) => PhoneParts.of({
    for (final table in syncedTables) table: const [],
    'Workout': [
      {'id': 'w', 'status': status},
    ],
    'WorkoutTemplate': [
      {'id': 'p'},
    ],
    if (hasWeight)
      'WeightEntry': [
        {'id': 'b', 'timestamp': 't', 'value': 80.0},
      ],
    if (hasEntries)
      'WorkoutExercise': [
        for (final n in [0, 1]) ...[
          {'id': 'w$n', 'workoutId': 'w', 'exerciseSlug': 's'},
          {'id': 'p$n', 'workoutTemplateId': 'p', 'exerciseSlug': 's'},
        ],
      ],
    'WorkoutSet': [
      for (var i = 0; i < sets; i++) ...[
        {
          'id': 'w$i',
          'workoutExerciseId': 'w${i % 2}',
          'setIndex': i,
          'isCompleted': done,
          'actualReps': 8,
          'actualWeight': kg,
        },
        {'id': 'p$i', 'workoutExerciseId': 'p${i % 2}', 'setIndex': i},
      ],
    ],
  });

  Map<String, Drop> drops(PhoneParts before, PhoneParts after) {
    final one = Amounts(phone: after, other: before.parts, isPhoneLater: true);
    // The same, seen from the other side.
    final two = Amounts(phone: before, other: after.parts, isPhoneLater: false);
    expect('${one.drops}', '${two.drops}');
    return one.drops;
  }

  Set<String> lost(PhoneParts before, PhoneParts after) => {
    for (final MapEntry(:key, value: drop) in drops(before, after).entries)
      if (isLost(key, drop.before, drop.after)) key,
  };

  test('what is the same, or has more, is no loss', () {
    expect(drops(phone(), phone()), isEmpty);
    expect(drops(phone(sets: 2), phone(sets: 4)), isEmpty);
  });

  test('a workout is lost with more than half of its sets', () {
    expect(drops(phone(), phone(sets: 2)).keys, {'workout/w', 'plan/p'});
    expect(lost(phone(), phone(sets: 2)), isEmpty);
    expect(lost(phone(), phone(sets: 1)), {'workout/w'});
    expect(lost(phone(), phone(sets: 0)), {'workout/w', 'plan/p'});
    expect(lost(phone(), phone(hasEntries: false)), {'workout/w', 'plan/p'});
  });

  test('and with more than half of one kind of value', () {
    expect(lost(phone(), phone(done: 0)), {'workout/w'});
    expect(lost(phone(), phone(kg: null)), {'workout/w'});
    expect(lost(phone(), phone(kg: 0)), {'workout/w'});
    expect(lost(phone(), phone(kg: 62.5)), isEmpty);
  });

  test('a weight is there or not, and a running workout does not count', () {
    expect(lost(phone(), phone(hasWeight: false)), {'weight/b'});
    final running = phone(sets: 0, status: 1);
    expect(
      Amounts(
        phone: running,
        other: phone().parts,
        isPhoneLater: true,
      ).drops.keys,
      {'plan/p'},
    );
  });

  test('one that is gone counts whatever was in it', () {
    expect(isLost('workout/w', const [0, 0], null), isTrue);
    expect(isLost('workout/w', const [0, 0], const [0, 0]), isFalse);
  });
}
