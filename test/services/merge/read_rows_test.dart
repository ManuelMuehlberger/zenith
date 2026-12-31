import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/database_helper.dart';
import 'package:zenith/services/merge/merge_rows.dart';
import 'package:zenith/services/merge/read_rows.dart';

import '../../helpers/test_database.dart';
import 'merge_fixtures.dart';

void main() {
  useTestDatabase();

  test('reads every row and column in the order they are stored', () async {
    final db = await DatabaseHelper().database;
    final data = Data()
      ..weight('b', DateTime(2026), 70)
      ..weight('a', DateTime(2027), 71)
      ..weight('c', DateTime(2025), 72);
    for (final row in data['WeightEntry']) {
      await db.insert('WeightEntry', row);
    }

    for (final partSize in [1, 2, 3, 100]) {
      final rows = await readRows(db, partSize: partSize);
      expect(rows.keys.toSet(), {...mergedTables.keys, ...leftTables});
      expect(rows['WeightEntry'], data['WeightEntry']);
      expect(rows['Exercise'], await db.query('Exercise', orderBy: 'rowid'));
      expect(rows['PlanDraft'], isEmpty);
    }
  });

  test('reads only the tables it is asked for', () async {
    final db = await DatabaseHelper().database;
    final rows = await readRows(db, tables: ['Gym', 'Exercise']);
    expect(rows.keys, ['Gym', 'Exercise']);
    expect(rows['Exercise'], await db.query('Exercise', orderBy: 'rowid'));
  });
}
