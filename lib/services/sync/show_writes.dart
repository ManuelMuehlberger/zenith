import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../merge/merge_rows.dart';
import 'part_key.dart';
import 'part_values.dart';
import 'phone_parts.dart';
import 'show_target.dart';
import 'sync_schema.dart';

/// The writes that make the tables of the phone hold what [target] says. Only
/// rows that differ are written. Nothing is read or written here.
// policy: allow-public-api how the book gets into the tables.
final class ShowWrites {
  ShowWrites(this.target, {required String Function() newId})
    : phone = target.phone {
    _profileId =
        phone.rows[profileTable.table]!.firstOrNull?['id'] as String? ??
        newId();
    _findOrphans();
    for (final table in rootTables) {
      _writeRoots(table);
    }
    singleTables.forEach(_writeSingles);
    _writeEntries();
    _writeAwards();
    _writeOrders();
    target.missingBundled.forEach(_writeBundled);
  }

  final ShowTarget target;
  final PhoneParts phone;
  late final String _profileId;

  /// In this order, so that an id is free before it is used again.
  final _deletes = <({String table, Row where})>[];
  final _updates = <({String table, Row where, Row values})>[];
  final _inserts = <TableRow>[];

  /// Rows that belong to nothing, by the id of what they once belonged to.
  final _orphanEntries = <Object?, List<Row>>{};
  final _orphanSets = <Object?, List<Row>>{};

  /// All that is written to a phone that has nothing.
  List<TableRow> get inserts => List.unmodifiable(_inserts);

  bool get isEmpty => _deletes.isEmpty && _updates.isEmpty && _inserts.isEmpty;

  /// Everything the phone has and the target does not, by key.
  Iterable<String> get gone =>
      phone.parts.keys.where((key) => !target.parts.containsKey(key));

  Future<void> run(DatabaseExecutor db) async {
    final batch = db.batch();
    for (final (:table, :where) in _deletes) {
      batch.delete(table, where: _where(where), whereArgs: _args(where));
    }
    for (final (:table, :where, :values) in _updates) {
      batch.update(
        table,
        values,
        where: _where(where),
        whereArgs: _args(where),
      );
    }
    for (final (:table, :row) in _inserts) {
      batch.insert(table, row);
    }
    await batch.commit(noResult: true);
  }

  static String _where(Row row) =>
      [for (final column in row.keys) '$column = ?'].join(' AND ');
  static List<Object?> _args(Row row) => [...row.values];

  void _delete(String table, Row where) =>
      _deletes.add((table: table, where: where));

  void _findOrphans() {
    final managed = {for (final row in phone.entries.values) row['id']};
    final all = <Object?>{};
    for (final row in phone.rows['WorkoutExercise']!) {
      all.add(row['id']);
      if (managed.contains(row['id'])) continue;
      final owner = row['workoutId'] ?? row['workoutTemplateId'];
      if (phone.leftAlone.contains(
        partKey([workoutTable.kind, '${row['workoutId']}']),
      )) {
        continue;
      }
      (_orphanEntries[owner] ??= []).add(row);
    }
    for (final row in phone.rows['WorkoutSet']!) {
      if (all.contains(row['workoutExerciseId'])) continue;
      (_orphanSets[row['workoutExerciseId']] ??= []).add(row);
    }
  }

  void _writeRoots(RootTable table) {
    final prefix = '${table.kind}/';
    final roots = {
      for (final key in [...phone.parts.keys, ...target.parts.keys])
        if (key.startsWith(prefix)) rootOf(key),
    };
    for (final root in roots) {
      final id = table.kind == profileTable.kind
          ? _profileId
          : wordsOf(root)[1];
      final where = {table.id: id};
      if (!target.isAlive(root)) {
        if (phone.isAlive(root)) _delete(table.table, where);
      } else if (phone.isAlive(root)) {
        _updateRoot(table, root, where);
      } else {
        _insertRoot(table, root, id);
      }
    }
  }

  void _updateRoot(RootTable table, String root, Row where) {
    final values = <String, Object?>{};
    for (final MapEntry(key: name, value: columns) in table.parts.entries) {
      final key = '$root/$name';
      final now = target.parts[key];
      if (now != phone.parts[key]) values.addAll(_row(now, columns));
    }
    if (values.isEmpty) return;
    _updates.add((table: table.table, where: where, values: values));
  }

  static Row _row(String? value, Columns columns) => filled(
    value == null ? null : jsonDecode(value) as Map<String, Object?>,
    columns,
  );

  void _insertRoot(RootTable table, String root, String id) {
    // Rows were left over whose parent is gone. This one would take them in.
    for (final entry in _orphanEntries.remove(id) ?? const <Row>[]) {
      _deleteEntry(entry['id']);
    }
    if (table.kind == workoutTable.kind) {
      _delete('WorkoutAchievement', {'workoutId': id});
    }
    _inserts.add((
      table: table.table,
      row: {
        table.id: id,
        ...table.fixed,
        for (final MapEntry(key: name, value: columns) in table.parts.entries)
          ..._row(target.parts['$root/$name'], columns),
      },
    ));
  }

  void _writeSingles(SingleTable table) {
    final prefix = '${table.kind}/';
    final keys = {
      for (final key in [...phone.parts.keys, ...target.parts.keys])
        if (key.startsWith(prefix)) key,
    };
    for (final key in keys) {
      final before = phone.parts[key];
      final now = target.parts[key];
      if (now == before) continue;
      final words = wordsOf(key);
      final where = {
        for (final (index, column) in table.id.indexed)
          column: words[index + 1],
      };
      if (now == null) {
        _delete(table.table, where);
        continue;
      }
      final values = _row(now, table.columns);
      if (before != null) {
        _updates.add((table: table.table, where: where, values: values));
        continue;
      }
      _inserts.add((
        table: table.table,
        row: {
          ...where,
          ...values,
          if (table.kind == weightTable.kind) 'userDataId': _profileId,
        },
      ));
    }
  }

  void _writeEntries() {
    for (final key in phone.entries.keys) {
      if (!target.parts.containsKey(key)) _deleteEntry(wordsOf(key)[1]);
    }
    for (final MapEntry(:key, :value) in target.parts.entries) {
      if (kindOf(key) != entryKind || phone.parts[key] == value) continue;
      final id = wordsOf(key)[1];
      final entry = jsonDecode(value) as Map<String, Object?>;
      final row = {
        ..._ownerColumns(entry['in']! as String),
        ...filled(entry, entryColumns),
      };
      if (phone.entries.containsKey(key)) {
        _updates.add((
          table: 'WorkoutExercise',
          where: {'id': id},
          values: row,
        ));
      } else {
        _freeEntry(id);
        _inserts.add((table: 'WorkoutExercise', row: {'id': id, ...row}));
      }
      _writeSets(id, phone.sets[key] ?? const [], entry['sets']! as List);
    }
  }

  static Row _ownerColumns(String owner) {
    final [kind, id] = wordsOf(owner);
    final isWorkout = kind == workoutTable.kind;
    return {
      'workoutId': isWorkout ? id : null,
      'workoutTemplateId': isWorkout ? null : id,
    };
  }

  void _deleteEntry(Object? id) {
    _delete('WorkoutSet', {'workoutExerciseId': id});
    _delete('WorkoutExercise', {'id': id});
  }

  void _freeEntry(String id) {
    if (_orphanSets.containsKey(id)) {
      _delete('WorkoutSet', {'workoutExerciseId': id});
    }
    for (final rows in _orphanEntries.values) {
      if (rows.any((row) => row['id'] == id)) return _deleteEntry(id);
    }
  }

  void _writeSets(String entry, List<Row> before, List<Object?> now) {
    final sets = now.cast<Map<String, Object?>>();
    final ids = [for (final set in sets) set['id']! as String];
    final old = {for (final row in before) row['id']! as String: row};
    for (final id in old.keys) {
      if (!ids.contains(id)) _delete('WorkoutSet', {'id': id});
    }
    final isInOrder = ids.join('/') == old.keys.join('/');
    for (final (index, set) in sets.indexed) {
      final row = {
        ...filled(set, setColumns),
        if (!isInOrder) 'setIndex': index,
      };
      final id = ids[index];
      if (old.containsKey(id)) {
        _updates.add((table: 'WorkoutSet', where: {'id': id}, values: row));
        continue;
      }
      if (_isOrphanSet(id)) _delete('WorkoutSet', {'id': id});
      _inserts.add((
        table: 'WorkoutSet',
        row: {'id': id, 'workoutExerciseId': entry, ...row},
      ));
    }
  }

  late final _orphanSetIds = {
    for (final rows in _orphanSets.values)
      for (final row in rows) row['id'],
    for (final row in phone.rows['WorkoutSet']!)
      if (_isOrphanEntry(row['workoutExerciseId'])) row['id'],
  };
  late final _orphanEntryIds = {
    for (final rows in _orphanEntries.values)
      for (final row in rows) row['id'],
  };
  bool _isOrphanEntry(Object? id) => _orphanEntryIds.contains(id);
  bool _isOrphanSet(String id) => _orphanSetIds.contains(id);

  void _writeAwards() {
    final keys = {
      for (final key in [...phone.parts.keys, ...target.parts.keys])
        if (key.endsWith('/$awardsPart')) key,
    };
    for (final key in keys) {
      final now = target.parts[key];
      if (now == phone.parts[key]) continue;
      final workout = wordsOf(key)[1];
      if (phone.parts.containsKey(key)) {
        _delete('WorkoutAchievement', {'workoutId': workout});
      }
      if (now == null) continue;
      for (final award in (jsonDecode(now) as List).cast<Row>()) {
        _inserts.add((
          table: 'WorkoutAchievement',
          row: {
            'id': award['id'],
            'workoutId': workout,
            ...filled(award, awardColumns),
          },
        ));
      }
    }
  }

  late final _insertedAt = {
    for (final (at, insert) in _inserts.indexed)
      (insert.table, insert.row['id']): at,
  };

  void _writeOrders() {
    // The app lists folders with the same place by name, so another name can
    // move one that stayed where it was.
    final isRenamed = _updates.any((row) => row.table == folderTable.table);
    for (final MapEntry(key: list, value: ids) in target.orders.entries) {
      final before = phone.orders[list] ?? const <String>[];
      final stayed = [
        for (final id in before)
          if (ids.contains(id)) id,
      ];
      // Rows that are new to a list have no place in it yet.
      final isSame =
          stayed.length == ids.length && stayed.join('/') == ids.join('/');
      if (isSame && !(isRenamed && list == foldersList)) continue;
      final table = list == foldersList
          ? folderTable.table
          : list.startsWith('entries/')
          ? 'WorkoutExercise'
          : planTable.table;
      for (final (index, id) in ids.indexed) {
        _place(table, id, index);
      }
    }
  }

  void _place(String table, String id, int index) {
    if (_insertedAt[(table, id)] case final at?) {
      final row = {..._inserts[at].row, 'orderIndex': index};
      _inserts[at] = (table: table, row: row);
      return;
    }
    _updates.add((
      table: table,
      where: {'id': id},
      values: {'orderIndex': index},
    ));
  }

  void _writeBundled(String key, String value) => _inserts.add((
    table: exerciseTable.table,
    row: {
      'slug': wordsOf(key)[1],
      ..._row(value, bundledColumns),
      'secondaryMuscleGroups': '[]',
      'instructions': '[]',
      'muscleActivation': '{}',
      'image': '',
      'isCustom': 0,
    },
  ));
}
