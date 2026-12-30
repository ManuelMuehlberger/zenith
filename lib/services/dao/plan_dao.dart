import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../../models/workout_exercise.dart';
import '../../models/workout_template.dart';
import '../database_helper.dart';
import 'cover_assignment.dart';
import 'deleted_rows.dart';
import 'workout_exercise_dao.dart';
import 'workout_set_dao.dart';
import 'workout_template_dao.dart';

/// A template with its exercises and sets.
// policy: allow-public-api used by the template service and the plan store.
typedef StoredPlan = ({
  WorkoutTemplate template,
  List<WorkoutExercise> exercises,
});

/// Changes to templates and folders that need several writes, each in one
/// transaction.
// policy: allow-public-api used by the template service.
class PlanDao {
  final WorkoutTemplateDao _templates = WorkoutTemplateDao();
  final WorkoutExerciseDao _exercises = WorkoutExerciseDao();
  final WorkoutSetDao _sets = WorkoutSetDao();

  Future<Database> get _database => DatabaseHelper().database;

  /// Every template with its exercises, in three queries.
  Future<List<StoredPlan>> readAll() async {
    final db = await _database;
    final templates = [
      for (final row in await db.query(
        _templates.tableName,
        orderBy: 'orderIndex, rowid',
      ))
        _templates.fromMap(row),
    ];
    final exercises = await _exercises.getWithSetsByTemplateIds([
      for (final template in templates) template.id,
    ]);
    final byTemplate = <String, List<WorkoutExercise>>{};
    for (final exercise in exercises) {
      byTemplate
          .putIfAbsent(exercise.workoutTemplateId!, () => [])
          .add(exercise);
    }
    return [
      for (final template in templates)
        (template: template, exercises: byTemplate[template.id] ?? const []),
    ];
  }

  /// Creates or updates the plans with all their exercises, or none of them.
  /// With [keepPlaces] each goes to the place in its folder that it names.
  Future<void> save(List<StoredPlan> plans, {bool keepPlaces = false}) async {
    final db = await _database;
    await db.transaction((txn) async {
      for (final plan in plans) {
        await _save(txn, plan, keepPlace: keepPlaces);
      }
      await CoverAssignment.fillTemplates(txn);
    });
  }

  /// Only name, folder and cover are written to an existing template. A plan
  /// that is new or moves goes to the end of its folder.
  Future<void> _save(
    Transaction txn,
    StoredPlan plan, {
    required bool keepPlace,
  }) async {
    final (:template, :exercises) = plan;
    final folderId = await _existingFolder(txn, template.folderId);
    final stored = await txn.query(
      _templates.tableName,
      columns: ['folderId', 'orderIndex'],
      where: 'id = ?',
      whereArgs: [template.id],
    );
    final stays = stored.isNotEmpty && stored.single['folderId'] == folderId;
    final map = {
      ...template.toMap(),
      'folderId': folderId,
      'orderIndex': keepPlace && template.orderIndex != null
          ? template.orderIndex
          : stays
          ? stored.single['orderIndex']
          : await _nextOrderIndex(txn, folderId),
    };
    if (stored.isEmpty) {
      await txn.insert(_templates.tableName, map);
    } else {
      await txn.update(
        _templates.tableName,
        {
          for (final column in [
            'name',
            'folderId',
            'orderIndex',
            'coverStyle',
            'coverColor',
          ])
            // A cover that is not given stays as stored.
            if (map.containsKey(column)) column: map[column],
          // Who says how the cover looks also says whether it has a picture.
          if (template.coverStyle != null) 'coverImage': template.coverImage,
        },
        where: 'id = ?',
        whereArgs: [template.id],
      );
    }
    await _exercises.replaceChildren(
      txn,
      'workoutTemplateId',
      template.id,
      exercises,
    );
  }

  Future<String?> _existingFolder(Transaction txn, String? id) async {
    if (id == null) return null;
    final rows = await txn.query(
      'WorkoutFolder',
      where: 'id = ?',
      whereArgs: [id],
    );
    return rows.isEmpty ? null : id;
  }

  Future<int> _nextOrderIndex(Transaction txn, String? folderId) async {
    final siblings = await _siblings(txn, folderId);
    return siblings.fold<int>(siblings.length, (next, row) {
      final index = (row['orderIndex'] as int?) ?? -1;
      return index >= next ? index + 1 : next;
    });
  }

  /// The templates of a folder, or without one, as they are listed.
  Future<List<Map<String, Object?>>> _siblings(
    Transaction txn,
    String? folderId,
  ) => txn.query(
    _templates.tableName,
    columns: ['id', 'orderIndex'],
    where: folderId == null ? 'folderId IS NULL' : 'folderId = ?',
    whereArgs: [?folderId],
    orderBy: 'orderIndex, rowid',
  );

  /// Copies a template with everything in it, right after the original.
  /// Returns the id of the copy.
  Future<String> duplicate(String id, {required String name}) async {
    final db = await _database;
    final copyId = const Uuid().v4();
    await db.transaction((txn) async {
      final source = (await txn.query(
        _templates.tableName,
        where: 'id = ?',
        whereArgs: [id],
      )).single;
      await txn.insert(_templates.tableName, {
        ...source,
        'id': copyId,
        'name': name,
        'lastUsed': null,
      });
      await _copyExercises(txn, id, copyId);
      final order = [
        for (final row in await _siblings(txn, source['folderId'] as String?))
          if (row['id'] != copyId) row['id']! as String,
      ];
      order.insert(order.indexOf(id) + 1, copyId);
      await _number(txn, _templates.tableName, order);
    });
    return copyId;
  }

  Future<void> _copyExercises(Transaction txn, String from, String to) async {
    final exercises = await txn.query(
      _exercises.tableName,
      where: 'workoutTemplateId = ?',
      whereArgs: [from],
      orderBy: 'orderIndex, rowid',
    );
    for (final exercise in exercises) {
      final exerciseId = const Uuid().v4();
      await txn.insert(_exercises.tableName, {
        ...exercise,
        'id': exerciseId,
        'workoutTemplateId': to,
      });
      final sets = await txn.query(
        _sets.tableName,
        where: 'workoutExerciseId = ?',
        whereArgs: [exercise['id']],
        orderBy: 'setIndex, rowid',
      );
      for (final set in sets) {
        await txn.insert(_sets.tableName, {
          ...set,
          'id': const Uuid().v4(),
          'workoutExerciseId': exerciseId,
        });
      }
    }
  }

  /// Deletes a template and returns how to put it back.
  Future<Future<void> Function()> delete(String id) async {
    final db = await _database;
    final rows = await db.transaction(
      (txn) => DeletedRows.take(txn, [
        (
          table: _sets.tableName,
          where:
              'workoutExerciseId IN (SELECT id FROM ${_exercises.tableName} '
              'WHERE workoutTemplateId = ?)',
          args: [id],
        ),
        (
          table: _exercises.tableName,
          where: 'workoutTemplateId = ?',
          args: [id],
        ),
        (table: _templates.tableName, where: 'id = ?', args: [id]),
      ]),
    );
    // Its folder may have been removed in the meantime.
    return () => rows.restore(
      (txn) => txn.rawUpdate(
        'UPDATE WorkoutTemplate SET folderId = NULL WHERE id = ? '
        'AND folderId NOT IN (SELECT id FROM WorkoutFolder)',
        [id],
      ),
    );
  }

  /// Marks the own exercise [slug] as deleted and takes it out of all plans, or
  /// does neither. Returns how to put both back. Workouts keep it.
  Future<Future<void> Function()> archiveExercise(String slug) async {
    final db = await _database;
    const inPlans = 'exerciseSlug = ? AND workoutTemplateId IS NOT NULL';
    late final List<Map<String, Object?>> entries;
    late final DeletedRows rows;
    await db.transaction((txn) async {
      entries = await txn.query(
        _exercises.tableName,
        columns: ['id', 'workoutTemplateId'],
        where: inPlans,
        whereArgs: [slug],
      );
      rows = await DeletedRows.take(txn, [
        (
          table: _sets.tableName,
          where:
              'workoutExerciseId IN (SELECT id FROM ${_exercises.tableName} '
              'WHERE $inPlans)',
          args: [slug],
        ),
        (table: _exercises.tableName, where: inPlans, args: [slug]),
      ]);
      await _setArchived(txn, slug, archived: true);
    });
    return () => rows.restore((txn) async {
      await _setArchived(txn, slug, archived: false);
      await _dropOrphans(txn, entries);
    });
  }

  Future<void> _setArchived(
    Transaction txn,
    String slug, {
    required bool archived,
  }) => txn.update(
    'Exercise',
    {'isArchived': archived ? 1 : 0},
    where: 'slug = ? AND isCustom = 1',
    whereArgs: [slug],
  );

  /// What was put back into a plan that was deleted since goes again.
  Future<void> _dropOrphans(
    Transaction txn,
    List<Map<String, Object?>> entries,
  ) async {
    for (final entry in entries) {
      final plan = await txn.query(
        _templates.tableName,
        where: 'id = ?',
        whereArgs: [entry['workoutTemplateId']],
      );
      if (plan.isNotEmpty) continue;
      await txn.delete(
        _sets.tableName,
        where: 'workoutExerciseId = ?',
        whereArgs: [entry['id']],
      );
      await txn.delete(
        _exercises.tableName,
        where: 'id = ?',
        whereArgs: [entry['id']],
      );
    }
  }

  /// Puts a template into a folder, or without one outside of them, before the
  /// template [before] or to the end. Returns how to put it back.
  Future<Future<void> Function()> movePlan(
    String id, {
    String? folderId,
    String? before,
  }) async {
    final db = await _database;
    late final Map<String, Object?> moved;
    late final String? target;
    late final List<Map<String, Object?>> siblings;
    await db.transaction((txn) async {
      moved = (await txn.query(
        _templates.tableName,
        columns: ['folderId', 'orderIndex'],
        where: 'id = ?',
        whereArgs: [id],
      )).single;
      target = await _existingFolder(txn, folderId);
      siblings = [
        for (final row in await _siblings(txn, target))
          if (row['id'] != id) row,
      ];
      await txn.update(
        _templates.tableName,
        {'folderId': target},
        where: 'id = ?',
        whereArgs: [id],
      );
      await _number(txn, _templates.tableName, _with(id, siblings, before));
    });
    return () => db.transaction((txn) async {
      for (final row in siblings) {
        // Not those that were moved elsewhere since.
        await txn.update(
          _templates.tableName,
          {'orderIndex': row['orderIndex']},
          where: 'id = ? AND folderId ${target == null ? 'IS NULL' : '= ?'}',
          whereArgs: [row['id'], ?target],
        );
      }
      // Its folder may have been removed in the meantime.
      final home = await _existingFolder(txn, moved['folderId'] as String?);
      await txn.update(
        _templates.tableName,
        {'folderId': home, 'orderIndex': moved['orderIndex']},
        where: 'id = ?',
        whereArgs: [id],
      );
    });
  }

  /// Puts a folder before the folder [before], or to the end. Returns how to
  /// put it back.
  Future<Future<void> Function()> moveFolder(
    String id, {
    String? before,
  }) async {
    final db = await _database;
    const table = 'WorkoutFolder';
    late final List<Map<String, Object?>> folders;
    await db.transaction((txn) async {
      folders = await txn.query(
        table,
        columns: ['id', 'orderIndex'],
        orderBy: 'orderIndex, name COLLATE NOCASE',
      );
      final others = [
        for (final row in folders)
          if (row['id'] != id) row,
      ];
      await _number(txn, table, _with(id, others, before));
    });
    return () => db.transaction((txn) async {
      for (final row in folders) {
        await txn.update(
          table,
          {'orderIndex': row['orderIndex']},
          where: 'id = ?',
          whereArgs: [row['id']],
        );
      }
    });
  }

  /// The ids of [rows] with [id] before [before], or at the end.
  List<String> _with(
    String id,
    List<Map<String, Object?>> rows,
    String? before,
  ) {
    final order = [for (final row in rows) row['id']! as String];
    final place = before == null ? -1 : order.indexOf(before);
    return order..insert(place < 0 ? order.length : place, id);
  }

  Future<void> _number(
    Transaction txn,
    String table,
    List<String> order,
  ) async {
    for (final (index, id) in order.indexed) {
      await txn.update(
        table,
        {'orderIndex': index},
        where: 'id = ?',
        whereArgs: [id],
      );
    }
  }

  /// Removes a folder. Its templates go to the end of those without a folder.
  /// Returns how to put both back.
  Future<Future<void> Function()> removeFolder(String id) async {
    final db = await _database;
    late final DeletedRows folder;
    late final List<Map<String, Object?>> moved;
    await db.transaction((txn) async {
      moved = await _siblings(txn, id);
      var next = await _nextOrderIndex(txn, null);
      for (final row in moved) {
        await txn.update(
          _templates.tableName,
          {'folderId': null, 'orderIndex': next++},
          where: 'id = ?',
          whereArgs: [row['id']],
        );
      }
      folder = await DeletedRows.take(txn, [
        (table: 'WorkoutFolder', where: 'id = ?', args: [id]),
      ]);
    });
    return () => folder.restore((txn) async {
      for (final row in moved) {
        // Not those that were moved elsewhere since.
        await txn.update(
          _templates.tableName,
          {'folderId': id, 'orderIndex': row['orderIndex']},
          where: 'id = ? AND folderId IS NULL',
          whereArgs: [row['id']],
        );
      }
    });
  }
}
