import 'package:sqflite/sqflite.dart';

import 'merge_rows.dart';

/// Names the row id in a query, where no column has that name.
const placeColumn = 'placeInTable';

/// Every row that matters for adding a backup, as it is stored, or those of
/// [tables]. In parts, as one answer with a long history would be large.
// policy: allow-public-api what a merge and the sync are planned from.
Future<Rows> readRows(
  DatabaseExecutor database, {
  int partSize = 2000,
  Iterable<String>? tables,
}) async {
  Future<List<Row>> read(String table) async {
    final rows = <Row>[];
    int? last;
    while (true) {
      final part = await database.rawQuery(
        'SELECT rowid AS $placeColumn, * FROM $table '
        '${last == null ? '' : 'WHERE rowid > $last '}'
        'ORDER BY rowid LIMIT $partSize',
      );
      rows.addAll([
        for (final row in part) {...row}..remove(placeColumn),
      ]);
      if (part.length < partSize) return rows;
      last = part.last[placeColumn]! as int;
    }
  }

  return {
    for (final table in tables ?? [...mergedTables.keys, ...leftTables])
      table: await read(table),
  };
}
