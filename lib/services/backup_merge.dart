import 'package:sqflite/sqflite.dart';

import 'backup_pictures.dart';
import 'database_safety.dart';
import 'merge/merge_plan.dart';
import 'merge/merge_rows.dart';
import 'merge/merge_undo.dart';
import 'merge/read_rows.dart';

/// The data of the phone is not what the shown numbers were worked out from.
// policy: allow-public-api tells the caller to compare again.
class PhoneChangedException implements Exception {
  const PhoneChangedException();

  @override
  String toString() => 'The data on the phone has changed.';
}

/// What adding a backup did, to take it back.
// policy: allow-public-api held by the undo of the backup store.
class AddedBackup {
  const AddedBackup._(this._plan, this._madeWay, this._pictures);

  final MergePlan _plan;

  /// The ready-made plans that made way, each row with its place.
  final List<TableRow> _madeWay;

  /// The names of the files that were added.
  final List<String> _pictures;
}

/// Adds a backup to the data on the phone and takes that back. Pictures come
/// first, as files with new names, then all rows in one transaction that is
/// checked before it counts. Whatever goes wrong leaves everything as it was.
// policy: allow-public-api the writing side of adding a backup.
class BackupMerge {
  const BackupMerge({required this.database, required this.files, this.onStep});

  /// The open database of the app. It is not closed: a workout can run.
  final Database database;
  final DatabaseFiles files;
  final RestoreStep? onStep;

  /// Android has a limit for the arguments of one query.
  static const _chunk = 500;

  /// Carries out [plan], which was made from [backup]. The file [staged] holds
  /// its pictures and is only read. Throws a [PhoneChangedException] if the plan
  /// would be another one by now.
  Future<AddedBackup> add(
    MergePlan plan, {
    required Rows backup,
    required String staged,
  }) async {
    final pictures = await BackupPictures.open(onStep: onStep);
    try {
      final names = await pictures.unpackNew(
        staged,
        plan.pictures,
        named: {...?await pictures.imagesIn(files.path)},
      );
      final named = plan.withPictures(names);
      await _keepSafetyCopy();
      onStep?.call();
      try {
        final placed = await pictures.placeNew();
        final madeWay = await database.transaction((txn) async {
          final phone = await readRows(txn);
          if (!planMerge(phone: phone, backup: backup).isSameAs(plan)) {
            throw const PhoneChangedException();
          }
          return _write(txn, named, phone);
        });
        onStep?.call();
        return AddedBackup._(named, madeWay, placed);
      } catch (_) {
        await pictures.undo();
        rethrow;
      }
    } finally {
      await pictures.discard();
    }
  }

  /// The copy that the next start falls back to if the data is lost. In a
  /// transaction, so that nothing is written while the file is copied.
  Future<void> _keepSafetyCopy() async {
    final state = await database.transaction(
      (_) => files.inspect(files.path, keepAs: files.lastGood),
    );
    if (state != DatabaseState.good) {
      throw StateError('No copy of the data could be made: ${state.name}');
    }
  }

  /// Returns the rows that made way.
  Future<List<TableRow>> _write(
    Transaction txn,
    MergePlan plan,
    Rows phone,
  ) async {
    final orphans = await _orphans(txn);
    final madeWay = await _takePlans(txn, plan.madeWay);
    onStep?.call();
    final columns = {
      for (final table in mergedTables.keys)
        table: {
          for (final column in await txn.rawQuery('PRAGMA table_info($table)'))
            column['name']! as String,
        },
    };
    for (var start = 0; start < plan.added.length; start += _chunk) {
      final batch = txn.batch();
      for (final (:table, :row) in plan.added.skip(start).take(_chunk)) {
        // Never over a row that is there: a taken id is an error.
        batch.insert(table, {
          for (final MapEntry(:key, :value) in row.entries)
            if (columns[table]!.contains(key)) key: value,
        }, conflictAlgorithm: ConflictAlgorithm.abort);
      }
      await batch.commit(noResult: true);
      onStep?.call();
    }
    await _check(txn, orphans: orphans, {
      for (final table in mergedTables.keys)
        table:
            phone[table]!.length +
            plan.added.where((added) => added.table == table).length -
            madeWay.where((gone) => gone.table == table).length,
    });
    await _checkExercises(txn, plan);
    onStep?.call();
    return madeWay;
  }

  /// Deletes the plans [ids] with all in them and returns their rows.
  Future<List<TableRow>> _takePlans(Transaction txn, Set<String> ids) async {
    final taken = <TableRow>[];
    for (final id in ids) {
      const ofPlan =
          'workoutExerciseId IN '
          '(SELECT id FROM WorkoutExercise WHERE workoutTemplateId = ?)';
      for (final (table, where) in const [
        ('WorkoutSet', ofPlan),
        ('WorkoutExercise', 'workoutTemplateId = ?'),
        ('WorkoutTemplate', 'id = ?'),
      ]) {
        final rows = await txn.rawQuery(
          'SELECT rowid AS $placeColumn, * FROM $table WHERE $where ORDER BY rowid',
          [id],
        );
        taken.insertAll(0, [for (final row in rows) (table: table, row: row)]);
        await txn.delete(table, where: where, whereArgs: [id]);
      }
    }
    return taken;
  }

  /// How many rows name a parent that is not there, by table and column.
  Future<Map<String, int>> _orphans(Transaction txn) async => {
    for (final (:table, :column, :parent) in parentColumns)
      '$table.$column':
          (await txn.rawQuery(
                'SELECT COUNT(*) FROM $table WHERE $column IS NOT NULL '
                'AND $column NOT IN (SELECT id FROM $parent)',
              )).single.values.single!
              as int,
  };

  /// Throws, and with that takes the transaction back, if the tables do not
  /// have the numbers of rows in [expected], a row lost its parent, or the
  /// file is damaged.
  Future<void> _check(
    Transaction txn,
    Map<String, int> expected, {
    required Map<String, int> orphans,
  }) async {
    for (final MapEntry(key: table, value: count) in expected.entries) {
      final rows = await txn.rawQuery('SELECT COUNT(*) FROM $table');
      if (rows.single.values.single != count) {
        throw StateError('$table has ${rows.single} rows instead of $count');
      }
    }
    for (final MapEntry(:key, :value) in (await _orphans(txn)).entries) {
      if (orphans[key] != value) throw StateError('$key lost its parent');
    }
    final damage = await txn.rawQuery('PRAGMA quick_check');
    if (damage.first.values.first != 'ok') {
      throw StateError('The database is damaged: ${damage.first}');
    }
  }

  /// Every exercise that an added row names is there, unless the backup itself
  /// lacks it.
  Future<void> _checkExercises(Transaction txn, MergePlan plan) async {
    final rows = await txn.query('Exercise', columns: ['slug']);
    final known = {for (final row in rows) row['slug'], ...plan.unknownSlugs};
    for (final (:table, :row) in plan.added) {
      if (table == 'WorkoutExercise' && !known.contains(row['exerciseSlug'])) {
        throw StateError('No exercise ${row['exerciseSlug']}');
      }
    }
  }

  /// Removes what [added] brought and nobody changed or used since, and puts
  /// back what made way. [onWeightsGone] hears of the body weights before.
  Future<void> takeBack(
    AddedBackup added, {
    Future<void> Function(Iterable<String> ids)? onWeightsGone,
  }) async {
    final pictures = await BackupPictures.open(onStep: onStep);
    try {
      // If the app ends in between, the next start removes them.
      await pictures.noteNew(added._pictures);
      await database.transaction((txn) async {
        final now = await readRows(txn);
        final orphans = await _orphans(txn);
        final gone = rowsToTakeBack(added._plan, now);
        await onWeightsGone?.call(gone['WeightEntry']!.cast<String>());
        for (final table in mergedTables.keys.toList().reversed) {
          await _delete(txn, table, gone[table]!.toList());
          onStep?.call();
        }
        final back = await _putBack(txn, added._madeWay);
        await _check(txn, orphans: orphans, {
          for (final table in mergedTables.keys)
            table:
                now[table]!.length -
                gone[table]!.length +
                back.where((name) => name == table).length,
        });
        onStep?.call();
      });
      onStep?.call();
    } finally {
      await pictures.removeUnused(added._pictures, files.path);
      await pictures.discard();
    }
  }

  Future<void> _delete(Transaction txn, String table, List<Object?> ids) async {
    for (var start = 0; start < ids.length; start += _chunk) {
      final chunk = ids.skip(start).take(_chunk).toList();
      final places = List.filled(chunk.length, '?').join(', ');
      await txn.delete(
        table,
        where: '${mergedTables[table]} IN ($places)',
        whereArgs: chunk,
      );
    }
  }

  /// Puts rows back where they were, and returns the table of each. The place
  /// matters, as it orders rows with the same number.
  Future<List<String>> _putBack(Transaction txn, List<TableRow> rows) async {
    final back = <String>[];
    for (final (:table, :row) in rows) {
      Future<bool> has(String column, Object? value) async => (await txn.query(
        table,
        columns: ['id'],
        where: '$column = ?',
        whereArgs: [value],
      )).isNotEmpty;
      if (await has('id', row['id'])) continue;
      final isFree = !await has('rowid', row[placeColumn]);
      await txn.insert(table, {
        ...{...row}..remove(placeColumn),
        if (isFree) 'rowid': row[placeColumn],
      });
      back.add(table);
    }
    return back;
  }
}
