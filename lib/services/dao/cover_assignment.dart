import 'package:sqflite/sqflite.dart';

/// Gives templates and workouts that have no cover one. The upgrade to version
/// 19 and every new row use the same rules.
// policy: allow-public-api shared by the template and workout DAOs.
class CoverAssignment {
  const CoverAssignment._();

  static const List<String> _styles = [
    'mosaic',
    'horizon',
    'rings',
    'bloom',
    'thread',
    'braid',
  ];
  static const List<String> _colors = [
    'orange',
    'peach',
    'steel',
    'night',
    'white',
  ];

  /// The cover of workout number [index], counted from 0.
  static ({String style, String color}) rotation(int index) => (
    style: _styles[index % _styles.length],
    color: _colors[index % _colors.length],
  );

  /// Covers templates in the order the list shows them: those without a folder,
  /// then folder by folder.
  static Future<void> fillTemplates(DatabaseExecutor db) async {
    final uncovered = await db.rawQuery('''
      SELECT t.id FROM WorkoutTemplate t
      LEFT JOIN WorkoutFolder f ON f.id = t.folderId
      WHERE t.coverStyle IS NULL
      ORDER BY t.folderId IS NOT NULL, IFNULL(f.orderIndex, 0), f.orderIndex,
        f.name COLLATE NOCASE, f.rowid, t.orderIndex, t.rowid
    ''');
    if (uncovered.isEmpty) {
      return;
    }
    var index = await _templateCount(db) - uncovered.length;
    for (final row in uncovered) {
      await _write(db, 'WorkoutTemplate', row['id'], rotation(index++));
    }
  }

  /// A workout gets the cover of its template, or of the workout it was
  /// started from. All others share one cover per name, which continues the
  /// rotation of the templates.
  static Future<void> fillWorkouts(DatabaseExecutor db) async {
    final uncovered = await db.query(
      'Workout',
      columns: ['id'],
      where: 'coverStyle IS NULL',
      limit: 1,
    );
    if (uncovered.isEmpty) {
      return;
    }
    await fillTemplates(db);
    final workouts = await db.query(
      'Workout',
      columns: ['id', 'name', 'templateId', 'coverStyle', 'coverColor'],
      orderBy: 'startedAt, rowid',
    );
    final sources = <Object?, _Cover>{
      for (final row in [...await db.query('WorkoutTemplate'), ...workouts])
        if (row['coverStyle'] != null) row['id']: _coverOf(row),
    };
    final byName = <Object?, _Cover>{
      for (final row in workouts)
        if (row['coverStyle'] != null &&
            !sources.containsKey(row['templateId']))
          row['name']: _coverOf(row),
    };
    final templateCount = await _templateCount(db);
    for (final row in workouts.where((row) => row['coverStyle'] == null)) {
      final cover =
          sources[row['templateId']] ??
          (byName[row['name']] ??= rotation(templateCount + byName.length));
      sources[row['id']] = cover;
      await _write(db, 'Workout', row['id'], cover);
    }
  }

  static _Cover _coverOf(Map<String, Object?> row) => (
    style: row['coverStyle']! as String,
    color: row['coverColor']! as String,
  );

  static Future<int> _templateCount(DatabaseExecutor db) async {
    final rows = await db.rawQuery('SELECT COUNT(*) FROM WorkoutTemplate');
    return rows.single.values.single! as int;
  }

  static Future<void> _write(
    DatabaseExecutor db,
    String table,
    Object? id,
    _Cover cover,
  ) => db.update(
    table,
    {'coverStyle': cover.style, 'coverColor': cover.color},
    where: 'id = ?',
    whereArgs: [id],
  );
}

typedef _Cover = ({String style, String color});
