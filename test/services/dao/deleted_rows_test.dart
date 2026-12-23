import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/dao/deleted_rows.dart';
import 'package:zenith/services/database_helper.dart';

import '../../helpers/test_database.dart';

void main() {
  useTestDatabase();

  Future<void> add(String id, String name) async =>
      (await DatabaseHelper().database).insert('WorkoutFolder', {
        'id': id,
        'name': name,
      });

  Future<List<Object?>> names() async => [
    for (final row in await (await DatabaseHelper().database).query(
      'WorkoutFolder',
      orderBy: 'rowid',
    ))
      row['name'],
  ];

  Future<DeletedRows> take(String id) async =>
      DeletedRows.take(await DatabaseHelper().database, [
        (table: 'WorkoutFolder', where: 'id = ?', args: [id]),
      ]);

  test('rows come back to their place, once', () async {
    for (final id in ['a', 'b', 'c']) {
      await add(id, id);
    }

    final rows = await take('b');
    expect(await names(), ['a', 'c']);
    await rows.restore();
    await rows.restore();

    expect(await names(), ['a', 'b', 'c']);
  });

  test('a place that was taken since is left to the new row', () async {
    await add('a', 'a');
    final rows = await take('a');
    await add('b', 'b');

    await rows.restore();

    expect(await names(), ['b', 'a']);
  });
}
