import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/merge/merge_plan.dart';
import 'package:zenith/services/merge/merge_rows.dart';
import 'package:zenith/services/merge/merge_undo.dart';

import 'merge_fixtures.dart';

void main() {
  late MergePlan plan;
  late Data phone;

  /// The phone after adding, which the tests then change.
  Data after(Data before, Data backup) {
    plan = planMerge(phone: before.rows, backup: backup.rows);
    final now = Data.empty();
    for (final MapEntry(key: table, value: rows) in before.rows.entries) {
      now[table].addAll([
        for (final row in rows) {...row},
      ]);
    }
    for (final (:table, :row) in plan.added) {
      now.add(table, {...row});
    }
    return now;
  }

  setUp(() {
    phone = after(
      Data()
        ..workout('mine', slugs: ['squat'])
        // Of a plan and an exercise that are only in the backup now.
        ..workout('old', plan: 'p', slugs: ['custom-sled']),
      Data()
        ..exercise('custom-sled', 'Sled')
        ..folder('f', 'Travel')
        ..plan('p', 'Push', slugs: ['custom-sled'], folder: 'f')
        ..workout('w', plan: 'p', slugs: ['custom-sled'])
        ..award('a', 'w')
        ..switched(1, 'w', 'squat', 'custom-sled')
        ..weight('kg', DateTime(2026, 5), 80),
    );
  });

  Map<String, Set<Object?>> gone() => rowsToTakeBack(plan, phone.rows);

  test('everything that was added goes, and nothing else', () {
    expect(gone(), {
      for (final table in mergedTables.keys)
        table: byId(plan.added, table).keys.toSet(),
    });
  });

  test('a set of a running workout stays, with the plan it uses', () {
    phone.workout('running', plan: 'p', slugs: ['custom-sled'], status: 1);

    final rows = gone();

    expect(rows['Workout'], {'w'});
    expect(rows['WorkoutExercise'], {'w-e0'});
    expect(rows['WorkoutTemplate'], isEmpty);
    expect(rows['WorkoutFolder'], isEmpty);
    expect(rows['Exercise'], isEmpty);
  });

  test('an exercise stays in a workout it was switched into', () {
    phone.switched(9, 'mine', 'squat', 'custom-sled');
    expect(gone()['Exercise'], isEmpty);
    expect(gone()['WorkoutTemplate'], {'p'});
  });

  test('a workout that was corrected stays whole, with what it uses', () {
    for (final change in <void Function()>[
      () => phone['WorkoutSet'].last['actualReps'] = 3,
      () => phone['Workout'].last['notes'] = 'was hard',
      () => phone.award('b', 'w'),
      () => phone['WorkoutSet'].removeLast(),
    ]) {
      phone = after(
        Data(),
        Data()
          ..plan('p', 'Push')
          ..workout('w', plan: 'p'),
      );
      expect(gone()['Workout'], {'w'});
      change();
      for (final MapEntry(key: table, value: ids) in gone().entries) {
        expect(ids, isEmpty, reason: table);
      }
    }
  });

  test('a plan that was changed stays, one that was moved goes', () {
    final row = phone['WorkoutTemplate'].single;
    row
      ..['orderIndex'] = 4
      ..['folderId'] = null;
    expect(gone()['WorkoutTemplate'], {'p'});
    row['name'] = 'Push day';
    expect(gone()['WorkoutTemplate'], isEmpty);
  });

  test('a folder that is used or renamed since stays', () {
    phone.plan('new', 'New', folder: 'f');
    expect(gone()['WorkoutFolder'], isEmpty);
    phone['WorkoutTemplate'].removeLast();
    expect(gone()['WorkoutFolder'], {'f'});
    phone['WorkoutFolder'].single['name'] = 'Hotel';
    expect(gone()['WorkoutFolder'], isEmpty);
  });

  test('a body weight or exercise that was changed stays', () {
    phone['WeightEntry'].single['value'] = 81.0;
    phone['Exercise'].single['name'] = 'Heavy sled';
    expect(gone()['WeightEntry'], isEmpty);
    expect(gone()['Exercise'], isEmpty);
  });

  test('the switches of a workout that was deleted since go too', () {
    for (final table in ['Workout', 'WorkoutExercise', 'WorkoutSet']) {
      phone[table].removeWhere((row) => '${row['id']}'.startsWith('w'));
    }
    phone['WorkoutAchievement'].clear();
    expect(gone()['Workout'], isEmpty);
    expect(gone()['ExerciseSwitch'], {1});
  });

  test('a switch goes with its exercise, and a changed one keeps both', () {
    final backup = Data()
      ..exercise('custom-sled', 'Sled')
      ..add('GymMachine', {'exerciseSlug': 'custom-sled', 'loadsPlates': 1});
    phone = after(Data(), backup);
    expect(gone()['GymMachine'], {'custom-sled'});
    expect(gone()['Exercise'], {'custom-sled'});

    phone['GymMachine'].clear();

    expect(gone()['Exercise'], isEmpty);
    expect(gone()['GymMachine'], isEmpty);
  });
}
