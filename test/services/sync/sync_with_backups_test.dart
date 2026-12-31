import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';
import 'package:zenith/services/backup_pictures.dart';
import 'package:zenith/services/database_helper.dart';
import 'package:zenith/services/sync/phone_book.dart';
import 'package:zenith/services/sync/sync_store.dart';

import '../merge/merge_fixtures.dart';
import '../merge/merge_harness.dart';

/// Saving, adding and restoring a backup do not mind whether a sync was set up
/// on either side.
void main() {
  final harness = MergeHarness();
  setUp(harness.setUp);
  tearDown(harness.tearDown);

  Data phone({String? cover}) => Data()
    ..exercise('custom-a', 'Sled')
    ..plan('p', 'Push', slugs: ['custom-a'])
    ..workout('here', slugs: ['custom-a'], cover: cover);
  Data other() => Data()
    ..exercise('custom-a', 'Rope')
    ..workout('there', slugs: ['custom-a']);

  Future<void> setUpSync() async {
    final db = await harness.database;
    await SyncStore.create(db);
    await SyncStore.write(db, SyncValue.writer, 'a' * 16);
    await db.transaction((txn) async {
      await (await PhoneBook.open(txn)).note(now: DateTime(2026));
    });
  }

  Future<void> save() => harness.service.exportData();
  Future<Set<Object?>> workouts() async => {
    for (final row in await harness.rows('Workout')) row['id'],
  };

  for (final isInBackup in [true, false]) {
    for (final isOnPhone in [true, false]) {
      final name =
          '${isInBackup ? 'with' : 'without'} its tables in the backup and '
          '${isOnPhone ? 'with' : 'without'} on the phone';

      Future<void> prepare() async {
        await harness.phoneHas(other());
        if (isInBackup) {
          // As an earlier version saved it.
          await setUpSync();
          await DatabaseHelper().close();
          final old = File('${harness.sandbox.path}/zenith_backup_old.db');
          await File(harness.live).copy(old.path);
          harness.picked = old.path;
        } else {
          await save();
        }
        await harness.phoneHas(phone(cover: 'cover_now.jpg'));
        harness.picture('cover_now.jpg')
          ..createSync(recursive: true)
          ..writeAsStringSync('now');
        if (isOnPhone) await setUpSync();
      }

      test('a backup is added $name', () async {
        await prepare();
        final before = await harness.dump();
        final picked = (await harness.service.openBackup())!;
        await picked.add();
        await picked.close();
        expect(await workouts(), {'here', 'there'});
        expectUntouched(before, await harness.dump());
        final db = await harness.database;
        expect(await SyncStore.exists(db), isOnPhone);
        if (!isOnPhone) return;
        // Nothing of the other book came along, only rows, which are found.
        final book = await SyncStore.readBook(db);
        expect(book.keys.where((key) => key.contains('there')), isEmpty);
        await db.transaction((txn) async {
          final own = await PhoneBook.open(txn);
          await own.note(now: DateTime(2027));
          expect(own.book, contains('workout/there/life'));
          expect(own.isUnsent, isTrue);
          final shown = await own.show(
            now: DateTime(2027),
            newId: () => 'none',
          );
          expect(shown.isChanged, isFalse);
        });
      });

      test('a backup is restored $name', () async {
        await prepare();
        expect(await harness.service.importData(), isTrue);
        expect(await workouts(), {'there'});
        // Other phones can still ask for it.
        expect(harness.picture('cover_now.jpg').existsSync(), isOnPhone);
        final db = await harness.database;
        // Another phone would go on as if it were the first one.
        expect(await SyncStore.exists(db), isFalse);
        expect(await db.getVersion(), DatabaseHelper.schemaVersion);
      });
    }
  }

  for (final (name, save) in [
    ('saved backup', () => harness.service.exportData()),
    ('copy of the rescue', () => harness.service.exportDatabaseFile()),
  ]) {
    test('a $name has no tables of the sync, the phone keeps them', () async {
      await harness.phoneHas(phone());
      await setUpSync();
      final before = await harness.dump();
      await save();
      expect(await harness.dump(), before);
      final bytes = File(harness.picked!).readAsBytesSync();
      expect(String.fromCharCodes(bytes), isNot(contains('SyncPart')));
      final copy = await openDatabase(harness.picked!, singleInstance: false);
      final tables = await harness.dump(copy)
        ..remove(BackupPictures.table);
      await copy.close();
      expect(tables, {
        for (final MapEntry(:key, :value) in before.entries)
          if (!SyncStore.tables.contains(key)) key: value,
      });
    });
  }

  test('a copy that has no tables of the sync is not written', () async {
    await harness.phoneHas(phone());
    await DatabaseHelper().close();
    final before = File(harness.live).readAsBytesSync();
    expect(await SyncStore.dropFrom(harness.live), isFalse);
    expect(File(harness.live).readAsBytesSync(), before);
  });
}
