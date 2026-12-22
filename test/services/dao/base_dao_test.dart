import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/models/workout_folder.dart';
import 'package:zenith/services/dao/workout_folder_dao.dart';

import '../../helpers/test_database.dart';

/// The operations every DAO shares, tested through the simplest one.
void main() {
  useTestDatabase();

  final dao = WorkoutFolderDao();

  Future<List<String>> names() async => [
    for (final folder in await dao.getAll()) folder.name,
  ];

  test('inserts, reads, updates and deletes by id', () async {
    final folder = WorkoutFolder(name: 'A');
    await dao.insert(folder);
    await dao.insert(WorkoutFolder(name: 'B'));

    expect((await dao.getById(folder.id))!.name, 'A');
    expect(await dao.getById('missing'), isNull);

    expect(await dao.update(folder.copyWith(name: 'C')), 1);
    expect(await names(), ['C', 'B']);
    expect(await dao.update(WorkoutFolder(name: 'missing')), 0);

    expect(await dao.delete(folder.id), 1);
    expect(await names(), ['B']);
    expect(await dao.deleteAll(), 1);
    expect(await names(), isEmpty);
  });

  test('an id cannot be inserted twice', () async {
    final folder = WorkoutFolder(name: 'A');
    await dao.insert(folder);

    await expectLater(dao.insert(folder.copyWith(name: 'B')), throwsException);
    expect(await names(), ['A']);
  });

  test('updateAll changes every record or none', () async {
    final a = WorkoutFolder(name: 'A');
    final b = WorkoutFolder(name: 'B');
    await dao.insert(a);
    await dao.insert(b);

    await dao.updateAll([a.copyWith(name: 'A2'), b.copyWith(name: 'B2')]);
    expect(await names(), ['A2', 'B2']);

    final db = await dao.database;
    await db.execute('''
      CREATE TRIGGER fail_b BEFORE UPDATE ON WorkoutFolder
      WHEN OLD.id = '${b.id}'
      BEGIN SELECT RAISE(ABORT, 'write refused by test'); END
    ''');
    await expectLater(
      dao.updateAll([a.copyWith(name: 'A3'), b.copyWith(name: 'B3')]),
      throwsException,
    );
    expect(await names(), ['A2', 'B2']);
  });

  test('upsert updates an existing record and inserts a new one', () async {
    final folder = WorkoutFolder(name: 'A');
    final db = await dao.database;

    await dao.upsert(db, dao.toMap(folder));
    await dao.upsert(db, dao.toMap(folder.copyWith(name: 'B')));

    expect(await names(), ['B']);
  });

  test('getWhereIn handles more values than SQLite accepts', () async {
    final folders = [
      for (var i = 0; i < 3; i++) WorkoutFolder(name: '$i', orderIndex: 2 - i),
    ];
    for (final folder in folders) {
      await dao.insert(folder);
    }
    final ids = [for (var i = 0; i < 33000; i++) 'missing-$i'];

    final found = await dao.getWhereIn('id', [
      folders.first.id,
      ...ids,
      folders.last.id,
    ]);

    expect(found.map((folder) => folder.name), ['0', '2']);
    expect(await dao.getWhereIn('id', []), isEmpty);
    final ordered = await dao.getWhereIn('id', [
      for (final folder in folders) folder.id,
    ], orderBy: 'orderIndex');
    expect(ordered.map((folder) => folder.name), ['2', '1', '0']);
  });
}
