import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';
import 'package:zenith/services/database_helper.dart';
import 'package:zenith/services/sync/part.dart';
import 'package:zenith/services/sync/sync_store.dart';

import '../../helpers/test_database.dart';

void main() {
  useTestDatabase();

  Future<List<Object?>> schema() async => [
    for (final row in await (await DatabaseHelper().database).query(
      'sqlite_master',
      orderBy: 'name',
    ))
      '${row['name']} ${row['sql']}',
  ];

  test('there are no tables before it is set up, and none after', () async {
    final db = await DatabaseHelper().database;
    final before = await schema();
    final version = await db.getVersion();
    expect(await SyncStore.exists(db), isFalse);

    await SyncStore.create(db);
    await SyncStore.create(db);
    expect(await SyncStore.exists(db), isTrue);
    expect(await db.getVersion(), version);
    expect((await schema()).toSet().containsAll(before), isTrue);

    await SyncStore.drop(db);
    expect(await SyncStore.exists(db), isFalse);
    expect(await schema(), before);
  });

  test('gives back what was written', () async {
    final db = await DatabaseHelper().database;
    await SyncStore.create(db);
    const stamp = '000000001-0000-aaaaaaaaaaaaaaaa';
    const book = {'a': Part(stamp, '1', over: stamp), 'b': Part(stamp, null)};
    await SyncStore.writeBook(db, book);
    expect(await SyncStore.readBook(db), book);
    await SyncStore.writeBook(db, {'a': const Part(stamp, '2')});
    expect((await SyncStore.readBook(db))['a']!.value, '2');

    await SyncStore.writeShown(db, {}, {'a': '1', 'b': '2'});
    await SyncStore.writeShown(db, {'a': '1', 'b': '2'}, {'b': '3', 'c': '4'});
    expect(await SyncStore.readShown(db), {'b': '3', 'c': '4'});

    await SyncStore.writeFile(
      db,
      const SyncFile('f', FileState.mine, size: 5, isNew: true, day: 3),
    );
    await SyncStore.writeFile(db, const SyncFile('g', FileState.broken));
    final file = (await SyncStore.readFiles(db))['f']!;
    expect(
      (file.state, file.size, file.isNew, file.holdsLost, file.day),
      (FileState.mine, 5, true, false, 3),
    );
    await SyncStore.tryFilesAgain(db);
    expect(
      [for (final file in (await SyncStore.readFiles(db)).values) file.state],
      [FileState.mine, FileState.untried],
    );

    await SyncStore.forgetFile(db, 'g');
    expect((await SyncStore.readFiles(db)).keys, ['f']);

    final loss = (time: DateTime(2026), before: [3, 2]);
    await SyncStore.writeLosses(db, 'here', {'a': loss, 'b': loss});
    await SyncStore.writeLosses(db, 'elsewhere', {'c': loss});
    await SyncStore.writeLosses(db, 'here', {'a': loss});
    final losses = await SyncStore.readLosses(db, 'here');
    expect((losses.keys.single, losses['a']!.time), ('a', loss.time));
    expect(losses['a']!.before, [3, 2]);
    expect(await SyncStore.readLosses(db, 'elsewhere'), hasLength(1));

    await SyncStore.write(db, SyncValue.latest, stamp);
    await SyncStore.write(db, SyncValue.unsent, 1);
    await SyncStore.write(db, SyncValue.unsent, null);
    expect(await SyncStore.readValues(db), {SyncValue.latest: stamp});
  });

  test('what a later version wrote is passed over', () async {
    final db = await DatabaseHelper().database;
    await SyncStore.create(db);
    await db.insert(SyncStore.values, {'key': 'later', 'value': '1'});
    await db.insert(SyncStore.files, {
      'name': 'f',
      'state': 'later',
      'isNew': 0,
      'holdsLost': 0,
      'day': 0,
    });
    expect(await SyncStore.readValues(db), isEmpty);
    expect(await SyncStore.readFiles(db), isEmpty);
  });
}
