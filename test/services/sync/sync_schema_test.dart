import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/database_helper.dart';
import 'package:zenith/services/sync/sync_schema.dart';

import '../../helpers/test_database.dart';

/// All columns the sync reads and writes of a table.
Map<String, Object?> _synced(String table) => {
  for (final root in rootTables)
    if (root.table == table)
      for (final columns in root.parts.values) ...columns,
  for (final single in singleTables)
    if (single.table == table) ...single.columns,
  if (table == 'WorkoutExercise') ...entryColumns,
  if (table == 'WorkoutSet') ...setColumns,
  if (table == 'WorkoutAchievement') ...awardColumns,
};

void main() {
  useTestDatabase();

  Future<List<Map<String, Object?>>> columnsOf(String table) async =>
      (await DatabaseHelper().database).rawQuery('PRAGMA table_info($table)');

  test('every table is synced, or named as one that is not', () async {
    final db = await DatabaseHelper().database;
    final rows = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' "
      "AND name NOT LIKE 'sqlite_%' AND name <> 'android_metadata'",
    );
    expect(
      {for (final row in rows) row['name']},
      {...syncedTables, ...unsyncedTables},
    );
  });

  /// If a new column is missing here, decide first: which others does it only
  /// make sense with? Then it goes into their part in sync_schema.dart. With a
  /// default it changes nothing on phones that do not have it yet.
  test('every column is in one part, or named as one that is not', () async {
    for (final table in syncedTables) {
      final names = {for (final row in await columnsOf(table)) row['name']};
      final synced = _synced(table).keys.toSet();
      expect({...synced, ...?otherColumns[table]}, names, reason: table);
      expect(
        synced.intersection(otherColumns[table] ?? {}),
        isEmpty,
        reason: table,
      );
    }
  });

  test('no column is in two parts of a row', () {
    for (final table in rootTables) {
      final all = [for (final part in table.parts.values) ...part.keys];
      expect(all.toSet(), hasLength(all.length), reason: table.kind);
    }
  });

  test('the usual value is the default of the column', () async {
    for (final table in syncedTables) {
      final rows = {
        for (final row in await columnsOf(table)) row['name']! as String: row,
      };
      for (final MapEntry(key: column, value: usual) in _synced(
        table,
      ).entries) {
        final stored = rows[column]!['dflt_value'] as String?;
        final isNeeded = rows[column]!['notnull'] == 1 && stored == null;
        if (isNeeded) {
          expect(usual, isNotNull, reason: '$table.$column cannot be empty');
        } else {
          expect(
            stored == null ? null : num.tryParse(stored) ?? stored,
            usual is String ? "'$usual'" : usual,
            reason: '$table.$column',
          );
        }
      }
    }
  });

  test('what holds a number is named as such', () async {
    for (final table in syncedTables) {
      final synced = _synced(table);
      for (final row in await columnsOf(table)) {
        final column = row['name']! as String;
        if (!synced.containsKey(column)) continue;
        expect(
          (wholeColumns.contains(column), realColumns.contains(column)),
          (row['type'] == 'INTEGER', row['type'] == 'REAL'),
          reason: '$table.$column',
        );
      }
    }
  });

  test('kinds are not used twice', () {
    final kinds = [
      for (final table in rootTables) table.kind,
      for (final table in singleTables) table.kind,
      entryKind,
      bundledKind,
      orderKind,
    ];
    expect(kinds.toSet(), hasLength(kinds.length));
  });
}
