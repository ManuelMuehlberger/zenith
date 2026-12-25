import 'package:sqflite/sqflite.dart';

import 'bundled_exercises.dart';
import 'dao/cover_assignment.dart';

/// The upgrades for the redesign. Version 19 adds profile settings and covers
/// and flattens the folders, version 21 removes the columns only the old app
/// used. No workout is deleted.
// policy: allow-public-api split out of DatabaseHelper, its only caller.
class RedesignMigration {
  const RedesignMigration._();

  static Future<void> run(DatabaseExecutor db) async {
    final addedFigure = await addColumns(db);
    // Only once, so that a figure chosen later is not overwritten.
    if (addedFigure) {
      await db.rawUpdate(
        "UPDATE UserData SET figure = 'male' WHERE gender = 'male'",
      );
    }
    await _flattenFolders(db);
    await CoverAssignment.fillTemplates(db);
    await CoverAssignment.fillWorkouts(db);
  }

  /// Also completes the tables of a new database, so that both have the same
  /// schema. Returns whether the profile had no figure yet.
  static Future<bool> addColumns(DatabaseExecutor db) async {
    final addedFigure = await _addColumn(
      db,
      'UserData',
      "figure TEXT NOT NULL DEFAULT 'female'",
    );
    for (final (table, definition) in [
      ('UserData', 'weeklyGoal INTEGER NOT NULL DEFAULT 3'),
      ('UserData', 'restSeconds INTEGER NOT NULL DEFAULT 120'),
      ('UserData', 'vibrate INTEGER NOT NULL DEFAULT 1'),
      ('WorkoutTemplate', 'coverStyle TEXT'),
      ('WorkoutTemplate', 'coverColor TEXT'),
      ('Workout', 'coverStyle TEXT'),
      ('Workout', 'coverColor TEXT'),
      ('Exercise', 'logsLevel INTEGER NOT NULL DEFAULT 1'),
    ]) {
      await _addColumn(db, table, definition);
    }
    return addedFigure;
  }

  /// The version 22 upgrade, also for a new database once it has its
  /// exercises: rest timer and plate settings, cover pictures and unsaved
  /// workout changes.
  static Future<void> addRunningColumns(DatabaseExecutor db) async {
    for (final definition in [
      'restTimer INTEGER NOT NULL DEFAULT 1',
      "plateColours TEXT NOT NULL DEFAULT 'zenith'",
      // 15 kg is off until switched on, as many gyms have none.
      "platesOffKg TEXT NOT NULL DEFAULT '15'",
      "platesOffLb TEXT NOT NULL DEFAULT ''",
    ]) {
      await _addColumn(db, 'UserData', definition);
    }
    for (final table in ['WorkoutTemplate', 'Workout']) {
      await _addColumn(db, table, 'coverImage TEXT');
    }
    final added = await _addColumn(
      db,
      'Exercise',
      'loadsPlates INTEGER NOT NULL DEFAULT 0',
    );
    // Only once, so that a switch changed later is not overwritten.
    if (added) {
      const slugs = BundledExercises.plateMachines;
      final places = List.filled(slugs.length, '?').join(', ');
      await db.update(
        'Exercise',
        {'loadsPlates': 1},
        where: 'isCustom = 0 AND slug IN ($places)',
        whereArgs: [...slugs],
      );
    }
    await db.execute('''
      CREATE TABLE IF NOT EXISTS PlanDraft (
        planId TEXT PRIMARY KEY,
        content TEXT NOT NULL,
        changedAt TEXT NOT NULL
      )
    ''');
  }

  /// The version 23 upgrade, also for a new database: the dumbbells of the
  /// gym. Empty means the usual ones.
  static Future<void> addDumbbellColumns(DatabaseExecutor db) async {
    for (final column in ['dumbbellsKg', 'dumbbellsLb']) {
      await _addColumn(db, 'UserData', "$column TEXT NOT NULL DEFAULT ''");
    }
  }

  static const Map<String, Set<String>> _oldColumns = {
    'UserData': {'birthdate', 'gender', 'theme'},
    'WorkoutFolder': {'parentFolderId'},
    'WorkoutTemplate': {'iconCodePoint', 'colorValue'},
    'Workout': {'iconCodePoint', 'colorValue'},
  };

  /// The version 21 upgrade. SQLite on older Android cannot drop a column, so
  /// each table is built again from a copy of its rows. Foreign keys have to be
  /// off, or dropping a table would delete or change the rows that refer to it.
  static Future<void> removeOldColumns(DatabaseExecutor db) async {
    // Folders that are gone were never cleared from workouts.
    await _releaseFromMissingFolders(db);
    for (final MapEntry(key: table, value: old) in _oldColumns.entries) {
      await _rebuildWithout(db, table, old);
    }
  }

  static Future<void> _rebuildWithout(
    DatabaseExecutor db,
    String table,
    Set<String> old,
  ) async {
    final columns = await db.rawQuery('PRAGMA table_info($table)');
    if (!columns.any((column) => old.contains(column['name']))) {
      return;
    }
    final kept = [
      for (final column in columns)
        if (!old.contains(column['name'])) column,
    ];
    final names = [for (final column in kept) column['name']].join(', ');
    final definitions = [
      for (final column in kept) _definition(column),
      ...await _foreignKeys(db, table, old),
    ].join(', ');

    // Renaming a table would rewrite the references of other tables.
    // The row ids are kept, because they break ties in the order of lists.
    await db.execute(
      'CREATE TABLE ${table}Copy AS SELECT rowid AS keptRowId, $names '
      'FROM $table',
    );
    await db.execute('DROP TABLE $table');
    await db.execute('CREATE TABLE $table ($definitions)');
    await db.execute(
      'INSERT INTO $table (rowid, $names) '
      'SELECT keptRowId, $names FROM ${table}Copy',
    );
    await db.execute('DROP TABLE ${table}Copy');
  }

  static String _definition(Map<String, Object?> column) => [
    column['name'],
    column['type'],
    if (column['pk'] != 0) 'PRIMARY KEY',
    if (column['notnull'] != 0) 'NOT NULL',
    if (column['dflt_value'] != null) 'DEFAULT ${column['dflt_value']}',
  ].join(' ');

  /// The references of [table] that stay. `Workout.templateId` was declared to
  /// refer to a workout, but holds the id of a template, so it refers to
  /// nothing now.
  static Future<List<String>> _foreignKeys(
    DatabaseExecutor db,
    String table,
    Set<String> old,
  ) async => [
    for (final key in await db.rawQuery('PRAGMA foreign_key_list($table)'))
      if (!old.contains(key['from']) && key['from'] != 'templateId')
        'FOREIGN KEY (${key['from']}) REFERENCES ${key['table']} '
            '(${key['to']}) ON DELETE ${key['on_delete']}',
  ];

  static Future<bool> _addColumn(
    DatabaseExecutor db,
    String table,
    String definition,
  ) async {
    final name = definition.split(' ').first;
    final columns = await db.rawQuery('PRAGMA table_info($table)');
    if (columns.any((column) => column['name'] == name)) {
      return false;
    }
    await db.execute('ALTER TABLE $table ADD COLUMN $definition');
    return true;
  }

  /// Moves everything in a nested folder to the outermost folder above it.
  /// A folder whose parent is missing, or that is part of a circle, counts as
  /// outermost. The old app did not show those, so they go to the end.
  static Future<void> _flattenFolders(DatabaseExecutor db) async {
    final folders = await db.query(
      'WorkoutFolder',
      orderBy: 'IFNULL(orderIndex, 0), orderIndex, name COLLATE NOCASE, rowid',
    );
    final parents = {
      for (final folder in folders)
        folder['id']! as String: folder['parentFolderId'] as String?,
    };
    final children = <String, List<String>>{};
    final shown = <String>[];
    final rescued = <Map<String, Object?>>[];
    for (final folder in folders) {
      final id = folder['id']! as String;
      final parent = parents[id];
      if (parent == null) {
        shown.add(id);
      } else if (!parents.containsKey(parent) || _isInCircle(id, parents)) {
        rescued.add(folder);
      } else {
        (children[parent] ??= []).add(id);
      }
    }

    await _makeOutermost(db, folders, shown, rescued);
    for (final root in [
      ...shown,
      for (final folder in rescued) folder['id']! as String,
    ]) {
      await _mergeInto(db, root, _descendants(root, children));
    }
    await _releaseFromMissingFolders(db);
  }

  static bool _isInCircle(String id, Map<String, String?> parents) {
    final seen = <String>{};
    var current = parents[id];
    while (current != null && seen.add(current)) {
      if (current == id) {
        return true;
      }
      current = parents[current];
    }
    return false;
  }

  static Future<void> _makeOutermost(
    DatabaseExecutor db,
    List<Map<String, Object?>> folders,
    List<String> shown,
    List<Map<String, Object?>> rescued,
  ) async {
    var orderIndex = 0;
    for (final folder in folders) {
      final index = (folder['orderIndex'] as int?) ?? 0;
      if (shown.contains(folder['id']) && index >= orderIndex) {
        orderIndex = index + 1;
      }
    }
    for (final folder in rescued) {
      await db.update(
        'WorkoutFolder',
        {'parentFolderId': null, 'orderIndex': orderIndex++},
        where: 'id = ?',
        whereArgs: [folder['id']],
      );
    }
    await db.rawUpdate(
      'UPDATE WorkoutFolder SET depth = 0 WHERE parentFolderId IS NULL',
    );
  }

  /// Depth first, the order in which the old screens list them.
  static List<String> _descendants(
    String folder,
    Map<String, List<String>> children,
  ) => [
    for (final child in children[folder] ?? const <String>[]) ...[
      child,
      ..._descendants(child, children),
    ],
  ];

  /// Moves the content of [descendants] into [root] and removes them.
  static Future<void> _mergeInto(
    DatabaseExecutor db,
    String root,
    List<String> descendants,
  ) async {
    if (descendants.isEmpty) {
      return;
    }
    final templates = [
      for (final folder in [root, ...descendants])
        ...await db.query(
          'WorkoutTemplate',
          columns: ['id'],
          where: 'folderId = ?',
          whereArgs: [folder],
          orderBy: 'orderIndex, rowid',
        ),
    ];
    for (final (index, template) in templates.indexed) {
      await db.update(
        'WorkoutTemplate',
        {'folderId': root, 'orderIndex': index},
        where: 'id = ?',
        whereArgs: [template['id']],
      );
    }
    for (final folder in descendants) {
      await db.update(
        'Workout',
        {'folderId': root},
        where: 'folderId = ?',
        whereArgs: [folder],
      );
      await db.delete('WorkoutFolder', where: 'id = ?', whereArgs: [folder]);
    }
  }

  /// A workout in a folder that does not exist is shown nowhere. It goes to
  /// the end of the workouts without a folder.
  static Future<void> _releaseFromMissingFolders(DatabaseExecutor db) async {
    const missing =
        'folderId IS NOT NULL '
        'AND folderId NOT IN (SELECT id FROM WorkoutFolder)';
    final lost = await db.query(
      'WorkoutTemplate',
      columns: ['id'],
      where: missing,
      orderBy: 'folderId, orderIndex, rowid',
    );
    if (lost.isNotEmpty) {
      final highest = await db.rawQuery(
        'SELECT MAX(orderIndex) FROM WorkoutTemplate WHERE folderId IS NULL',
      );
      var orderIndex = ((highest.single.values.single as int?) ?? -1) + 1;
      for (final template in lost) {
        await db.update(
          'WorkoutTemplate',
          {'folderId': null, 'orderIndex': orderIndex++},
          where: 'id = ?',
          whereArgs: [template['id']],
        );
      }
    }
    await db.rawUpdate('UPDATE Workout SET folderId = NULL WHERE $missing');
  }
}
