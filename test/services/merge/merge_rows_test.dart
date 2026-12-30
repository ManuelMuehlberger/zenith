import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/database_helper.dart';
import 'package:zenith/services/merge/merge_rows.dart';

import '../../helpers/test_database.dart';
import 'merge_fixtures.dart';

/// Every column of the tables that adding a backup writes. If a new one is
/// missing here, decide first: does it name another row, an exercise or a
/// picture? Then lib/services/merge has to follow it, see "Adding a backup" in
/// docs/database_schema.md.
const _columns = {
  'Exercise':
      'animation equipment exerciseIntensity image instructions isArchived '
      'isBodyWeightExercise isCustom loadsPlates logsLevel muscleActivation '
      'name primaryMuscleGroup secondaryMuscleGroups slug type',
  'GymMachine': 'exerciseSlug gymId loadsPlates',
  'WorkoutFolder': 'depth id name orderIndex',
  'WorkoutTemplate':
      'coverColor coverImage coverStyle description folderId id lastUsed name '
      'notes orderIndex',
  'Workout':
      'completedAt coverColor coverImage coverStyle description folderId id '
      'lastUsed mood name notes orderIndex startedAt status templateId',
  'WorkoutExercise':
      'exerciseSlug id notes orderIndex topReps weightWay workoutId '
      'workoutTemplateId',
  'WorkoutSet':
      'actualDifficulty actualDurationSeconds actualReps actualWeight '
      'changedReps changedWeight id isCompleted kind setIndex startReps '
      'startWeight targetDifficulty targetDurationSeconds targetReps '
      'targetRestSeconds targetWeight workoutExerciseId',
  'WorkoutAchievement':
      'earnedAt id metricsJson reason ruleId title type workoutId',
  'ExerciseSwitch': 'fromSlug id switchedAt toSlug workoutId',
  'WeightEntry': 'id timestamp userDataId value',
};

void main() {
  group('the schema', () {
    useTestDatabase();

    test('has no table that adding a backup does not know', () async {
      final db = await DatabaseHelper().database;
      final rows = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table' "
        "AND name NOT LIKE 'sqlite_%' AND name <> 'android_metadata'",
      );
      expect(
        {for (final row in rows) row['name']},
        {...mergedTables.keys, ...leftTables},
      );
    });

    test('has no column that adding a backup does not know', () async {
      final db = await DatabaseHelper().database;
      for (final table in mergedTables.keys) {
        final rows = await db.rawQuery('PRAGMA table_info($table)');
        final names = [for (final row in rows) row['name']! as String]..sort();
        expect(names.join(' '), _columns[table], reason: table);
      }
    });
  });

  test('another id is always the same and never the first', () {
    expect(otherId('a'), otherId('a'));
    expect({
      'a',
      otherId('a'),
      otherId('b'),
      otherId(otherId('a')),
    }, hasLength(4));
  });

  test('names are the same without case and spaces around them', () {
    expect(textKey(' Push Day '), textKey('push day'));
    expect(textKey('Push day'), isNot(textKey('Pushday')));
    expect(textKey(null), '');
  });

  test('an id is taken once', () {
    final phone = PhoneRows((Data()..workout('w')).rows);
    expect(phone.freeId('Workout', 'new'), 'new');
    expect(phone.freeId('Workout', 'new'), otherId('new'));
    expect(phone.freeId('Workout', 'w'), otherId('w'));
    expect(phone.freeId('Workout', 'w'), otherId(otherId('w')));
    expect(phone.freeId('WorkoutSet', 'w-e0-s0'), otherId('w-e0-s0'));
  });

  test('an id that left over rows name is taken too', () {
    final data = Data()..workout('gone');
    data['Workout'].clear();
    final phone = PhoneRows(data.rows);
    expect(phone.idOnPhone('Workout', 'gone'), isNull);
    expect(phone.freeId('Workout', 'gone'), otherId('gone'));
  });

  test('a row is found under the id it got when it was added', () {
    final data = Data()..workout(otherId('w'));
    final phone = PhoneRows(data.rows);
    expect(phone.idOnPhone('Workout', 'w'), otherId('w'));
    expect(phone.byId('Workout', otherId('w'))!['status'], 2);
    expect(phone['Workout'], hasLength(1));
  });
}
