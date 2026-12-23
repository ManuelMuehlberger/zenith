import 'package:sqflite/sqflite.dart';

import '../database_helper.dart';

/// The rows of one table that belong to a deletion.
// policy: allow-public-api what a deletion takes.
typedef RowSelection = ({String table, String where, List<Object?> args});

/// Rows taken out of the database exactly as they were, to put them back.
// policy: allow-public-api what deletions can be undone with.
class DeletedRows {
  DeletedRows._(this._rows);

  final List<(String, Map<String, Object?>)> _rows;

  /// Reads and deletes the selected rows. Name children before their parents,
  /// because a selection may look at the rows of a later one.
  static Future<DeletedRows> take(
    DatabaseExecutor db,
    List<RowSelection> selections,
  ) async {
    final rows = <(String, Map<String, Object?>)>[];
    for (final (:table, :where, :args) in selections) {
      final found = await db.rawQuery(
        'SELECT rowid AS position, * FROM $table WHERE $where ORDER BY rowid',
        args,
      );
      rows.addAll([for (final row in found) (table, row)]);
      await db.delete(table, where: where, whereArgs: args);
    }
    return DeletedRows._(rows);
  }

  /// Puts the rows back in one transaction, parents first. Rows that are there
  /// again are left alone, so a second undo does nothing. [then] can adjust
  /// what a later change made impossible.
  Future<void> restore([Future<void> Function(Transaction txn)? then]) async {
    final db = await DatabaseHelper().database;
    await db.transaction((txn) async {
      for (final (table, row) in _rows.reversed) {
        await _insert(txn, table, row);
      }
      await then?.call(txn);
    });
  }

  /// Keeps the place in the table where it is still free, because rows with the
  /// same order index are listed by it.
  Future<void> _insert(
    Transaction txn,
    String table,
    Map<String, Object?> row,
  ) async {
    if (await _has(txn, table, 'id', row['id'])) return;
    final values = {...row};
    final position = values.remove('position');
    if (!await _has(txn, table, 'rowid', position)) values['rowid'] = position;
    await txn.insert(table, values);
  }

  Future<bool> _has(
    Transaction txn,
    String table,
    String column,
    Object? value,
  ) async => (await txn.query(
    table,
    where: '$column = ?',
    whereArgs: [value],
  )).isNotEmpty;
}
