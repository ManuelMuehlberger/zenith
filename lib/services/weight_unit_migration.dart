import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../utils/unit_converter.dart';

/// The version 17 upgrade. Earlier versions stored weights as they were typed,
/// so a profile set to pounds has pounds in the database. They are converted
/// to kilograms once. Weights typed before a switch from kg to lbs cannot be
/// told apart and are converted as well.
// policy: allow-public-api split out of DatabaseHelper, its only caller.
class WeightUnitMigration {
  const WeightUnitMigration._();

  static Future<void> run(DatabaseExecutor db) async {
    final imperial = await db.query(
      'UserData',
      where: 'units = ?',
      whereArgs: ['imperial'],
    );
    if (imperial.isEmpty) {
      return;
    }
    const factor = UnitConverter.kilogramsPerPound;
    await db.rawUpdate(
      'UPDATE WorkoutSet SET targetWeight = targetWeight * ?, '
      'actualWeight = actualWeight * ?',
      [factor, factor],
    );
    await db.rawUpdate('UPDATE WeightEntry SET value = value * ?', [factor]);
    await _convertAchievements(db);
  }

  /// The awards were written with "kg" after a number of pounds.
  static Future<void> _convertAchievements(DatabaseExecutor db) async {
    await db.rawUpdate(
      "UPDATE WorkoutAchievement SET reason = replace(reason, ' kg ', ' lbs ')",
    );
    final rows = await db.query(
      'WorkoutAchievement',
      columns: ['id', 'metricsJson'],
    );
    for (final row in rows) {
      final metrics = jsonDecode(row['metricsJson'] as String? ?? '{}');
      if (metrics is! Map || metrics['totalWeight'] is! num) {
        continue;
      }
      metrics['totalWeight'] =
          (metrics['totalWeight'] as num) * UnitConverter.kilogramsPerPound;
      await db.update(
        'WorkoutAchievement',
        {'metricsJson': jsonEncode(metrics)},
        where: 'id = ?',
        whereArgs: [row['id']],
      );
    }
  }
}
