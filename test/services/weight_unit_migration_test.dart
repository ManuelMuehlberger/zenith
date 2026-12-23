import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:zenith/services/database_helper.dart';

import '../helpers/test_database.dart';
import '../helpers/version18.dart';

void main() {
  useTestDatabase();

  /// Stores one of each weight as version 16 did, then upgrades.
  Future<Map<String, Object?>> upgradeWith(String units) async {
    final path = await DatabaseHelper().databasePath;
    await createVersion18(path);
    final db = await openDatabase(path, singleInstance: false);
    await db.insert('UserData', {
      'id': 'user',
      'name': 'Test',
      'birthdate': '1990-01-01',
      'units': units,
      'createdAt': '2026-01-01',
    });
    await db.insert('WeightEntry', {
      'id': 'weight',
      'userDataId': 'user',
      'timestamp': '2026-01-01',
      'value': 200.0,
    });
    await db.insert('Workout', {'id': 'workout', 'name': 'w', 'status': 2});
    await db.insert('WorkoutExercise', {
      'id': 'exercise',
      'workoutId': 'workout',
      'exerciseSlug': 'bench-press',
    });
    await db.insert('WorkoutSet', {
      'id': 'set',
      'workoutExerciseId': 'exercise',
      'setIndex': 0,
      'targetWeight': 100.0,
    });
    await db.insert('WorkoutAchievement', {
      'id': 'award',
      'workoutId': 'workout',
      'ruleId': 'heavy',
      'type': 'heavy',
      'title': 'Heavy',
      'reason': 'Moved 12000 kg of completed volume.',
      'earnedAt': '2026-01-01',
      'metricsJson': '{"totalWeight":12000,"completedSets":4}',
    });
    await db.setVersion(16);
    await db.close();

    final upgraded = await DatabaseHelper().database;
    final set = (await upgraded.query('WorkoutSet')).single;
    final award = (await upgraded.query('WorkoutAchievement')).single;
    return {
      'body': (await upgraded.query('WeightEntry')).single['value'],
      'target': set['targetWeight'],
      'actual': set['actualWeight'],
      'reason': award['reason'],
      'volume':
          (jsonDecode(award['metricsJson']! as String) as Map)['totalWeight'],
    };
  }

  test('converts the pounds of an imperial profile to kilograms', () async {
    final stored = await upgradeWith('imperial');

    expect(stored['body'], closeTo(90.718474, 1e-9));
    expect(stored['target'], closeTo(45.359237, 1e-9));
    expect(stored['actual'], isNull);
    expect(stored['volume'], closeTo(5443.10844, 1e-6));
    expect(stored['reason'], 'Moved 12000 lbs of completed volume.');
  });

  test('leaves the kilograms of a metric profile alone', () async {
    final stored = await upgradeWith('metric');

    expect(stored['body'], 200);
    expect(stored['target'], 100);
    expect(stored['volume'], 12000);
    expect(stored['reason'], 'Moved 12000 kg of completed volume.');
  });
}
