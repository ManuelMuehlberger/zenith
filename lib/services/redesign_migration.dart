import 'package:sqflite/sqflite.dart';

import 'dao/cover_assignment.dart';

/// The version 19 upgrade for the redesign: profile settings, covers, and
/// folders that no longer contain folders. No workout is deleted.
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
