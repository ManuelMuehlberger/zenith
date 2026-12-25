import 'package:logging/logging.dart';
import 'package:sqflite/sqflite.dart';

import '../domain/similarity.dart';
import 'database_helper.dart';

/// The exercises that were switched out in workouts, kept in the database and
/// in memory, so that they can be asked for while a page is built.
// policy: allow-public-api used by the exercise and the session store.
class ExerciseSwitchService {
  ExerciseSwitchService._();
  static final ExerciseSwitchService instance = ExerciseSwitchService._();

  static const _table = 'ExerciseSwitch';

  final _logger = Logger('ExerciseSwitchService');
  final _helper = DatabaseHelper();
  List<ExerciseSwitch> _switches = const [];

  List<ExerciseSwitch> get switches => _switches;

  /// The version 24 upgrade, also for a new database.
  static Future<void> createTable(DatabaseExecutor db) => db.execute('''
    CREATE TABLE IF NOT EXISTS $_table (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      workoutId TEXT NOT NULL,
      fromSlug TEXT NOT NULL,
      toSlug TEXT NOT NULL,
      switchedAt TEXT NOT NULL
    )
  ''');

  Future<void> load() async {
    final db = await _helper.database;
    final rows = await db.query(_table, orderBy: 'id');
    _switches = List.unmodifiable([
      for (final row in rows)
        ExerciseSwitch(
          from: row['fromSlug']! as String,
          to: row['toSlug']! as String,
          at: DateTime.parse(row['switchedAt']! as String),
        ),
    ]);
  }

  /// Switching twice in a row keeps only where it started and where it ended,
  /// and switching back keeps nothing. [hasSets] tells that sets of [from] were
  /// logged: then it was done, and the switch away from it counts by itself.
  Future<void> record({
    required String workoutId,
    required String from,
    required String to,
    required DateTime at,
    bool hasSets = false,
  }) async {
    final db = await _helper.database;
    await db.transaction((txn) async {
      final before = await txn.query(
        _table,
        where: 'workoutId = ? AND toSlug = ?',
        whereArgs: [workoutId, from],
        orderBy: 'id DESC',
        limit: 1,
      );
      final first = before.firstOrNull;
      if (first != null && first['fromSlug'] == to) {
        await txn.delete(_table, where: 'id = ?', whereArgs: [first['id']]);
        return;
      }
      final values = {'toSlug': to, 'switchedAt': at.toIso8601String()};
      if (first != null && !hasSets) {
        await txn.update(
          _table,
          values,
          where: 'id = ?',
          whereArgs: [first['id']],
        );
      } else {
        await txn.insert(_table, {
          ...values,
          'workoutId': workoutId,
          'fromSlug': from,
        });
      }
    });
    await load();
    _logger.info('Noted a switch');
  }

  /// For a workout that is discarded.
  Future<void> forget(String workoutId) async {
    final db = await _helper.database;
    await db.delete(_table, where: 'workoutId = ?', whereArgs: [workoutId]);
    await load();
  }
}
