import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:zenith/services/sync/worker_database.dart';

import '../../helpers/test_database.dart' show quickDatabaseFactory;

void main() {
  late Database db;
  late DatabaseHost host;
  late WorkerDatabase worker;

  setUp(() async {
    sqfliteFfiInit();
    db = await quickDatabaseFactory.openDatabase(inMemoryDatabasePath);
    await db.execute('CREATE TABLE T (id INTEGER PRIMARY KEY, name TEXT)');
    host = DatabaseHost(() async => db);
    worker = WorkerDatabase(
      (number, work) => work == null ? host.begin() : host.run(number, work),
      host.end,
      'path',
    );
  });
  tearDown(() => db.close());

  Future<List<Object?>> names() async => [
    for (final row in await db.query('T', orderBy: 'id')) row['name'],
  ];

  test('does all that the sync needs', () async {
    await worker.transaction((txn) async {
      expect(await txn.insert('T', {'id': 1, 'name': 'a'}), 1);
      await txn.insert('T', {
        'id': 1,
        'name': 'b',
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      await txn.execute("INSERT INTO T VALUES (2, 'c')");
      expect(
        await txn.update('T', {'name': 'd'}, where: 'id = ?', whereArgs: [2]),
        1,
      );
      final batch = txn.batch()
        ..insert('T', {'id': 3, 'name': 'e'})
        ..insert('T', {'id': 4, 'name': 'f'})
        ..update('T', {'name': 'g'}, where: 'id = ?', whereArgs: [3])
        ..delete('T', where: 'id = ?', whereArgs: [4]);
      expect(batch.length, 4);
      await batch.commit(noResult: true);
      expect(await txn.delete('T', where: 'id = ?', whereArgs: [1]), 1);
    });

    expect(await names(), ['d', 'g']);
    expect(
      await worker.query(
        'T',
        columns: ['name'],
        where: 'id > ?',
        whereArgs: [1],
        orderBy: 'id DESC',
        limit: 1,
      ),
      [
        {'name': 'g'},
      ],
    );
    expect(await worker.rawQuery('SELECT count(*) AS n FROM T'), [
      {'n': 2},
    ]);
    expect(worker.path, 'path');
  });

  test('a long batch arrives in its order', () async {
    await worker.transaction((txn) async {
      final batch = txn.batch();
      for (var i = 0; i < 1001; i++) {
        batch.insert('T', {'id': i, 'name': '$i'});
      }
      batch.delete('T', where: 'id < 1000');
      await batch.commit(noResult: true);
    });
    expect(await names(), ['1000']);
  });

  test('takes everything back after an error', () async {
    await expectLater(
      worker.transaction((txn) async {
        await txn.insert('T', {'id': 1, 'name': 'a'});
        throw StateError('no');
      }),
      throwsStateError,
    );
    await expectLater(
      worker.transaction((txn) async {
        await txn.insert('T', {'id': 1, 'name': 'a'});
        await txn.insert('T', {'id': 1, 'name': 'b'});
      }),
      throwsA(isA<DatabaseException>()),
    );
    expect(await names(), isEmpty);
    expect(await worker.transaction((_) async => 7), 7);
  });

  test('the app can end a transaction at once', () async {
    final isIn = Completer<void>();
    final goOn = Completer<void>();
    final run = worker.transaction((txn) async {
      await txn.insert('T', {'id': 1, 'name': 'theirs'});
      isIn.complete();
      await goOn.future;
      await txn.insert('T', {'id': 2, 'name': 'theirs'});
    });
    final failed = expectLater(run, throwsA(isA<Abandoned>()));
    await isIn.future;

    host.abandon();
    // What the app writes does not wait for the worker.
    await db.insert('T', {'id': 3, 'name': 'own'});
    expect(await names(), ['own']);

    goOn.complete();
    await failed;
    await expectLater(
      worker.transaction((_) async {}),
      throwsA(isA<Abandoned>()),
    );
    await expectLater(worker.query('T'), throwsA(isA<Abandoned>()));
    expect(await names(), ['own']);
  });

  test('a transaction that the app ended never says that it counts', () async {
    final isIn = Completer<void>();
    final goOn = Completer<void>();
    final run = worker.transaction((txn) async {
      await txn.insert('T', {'id': 1, 'name': 'theirs'});
      isIn.complete();
      await goOn.future;
    });
    final failed = expectLater(run, throwsA(isA<Abandoned>()));
    await isIn.future;
    host.abandon();
    goOn.complete();
    await failed;
    expect(await names(), isEmpty);
  });

  test('a transaction that is done is not taken back', () async {
    await worker.transaction((txn) => txn.insert('T', {'id': 1, 'name': 'a'}));
    host.abandon();
    expect(await names(), ['a']);
  });

  test('refuses what it does not send on', () async {
    expect(worker.batch, throwsUnsupportedError);
    expect(worker.close, throwsUnsupportedError);
    expect(() => worker.isOpen, throwsUnsupportedError);
    await expectLater(worker.query('T', offset: 1), throwsUnsupportedError);
    await expectLater(
      worker.insert('T', {'id': 1}, nullColumnHack: 'name'),
      throwsUnsupportedError,
    );
    await expectLater(
      worker.update('T', {
        'id': 1,
      }, conflictAlgorithm: ConflictAlgorithm.ignore),
      throwsUnsupportedError,
    );
    await worker.transaction((txn) async {
      final batch = txn.batch();
      expect(
        () => batch.insert('T', {'id': 1}, nullColumnHack: 'name'),
        throwsUnsupportedError,
      );
      expect(
        () => batch.update('T', {
          'id': 1,
        }, conflictAlgorithm: ConflictAlgorithm.ignore),
        throwsUnsupportedError,
      );
      expect(() => batch.execute('DROP TABLE T'), throwsUnsupportedError);
    });
  });

  test('a file of its own can be closed', () async {
    var isClosed = false;
    final own = WorkerDatabase(
      (number, work) => host.run(number, work!),
      host.end,
      'copy',
      onClose: () async => isClosed = true,
    );
    await own.close();
    expect(isClosed, isTrue);
  });
}
