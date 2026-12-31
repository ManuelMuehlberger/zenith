import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';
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

  Data phone() => Data()
    ..exercise('custom-a', 'Sled')
    ..plan('p', 'Push', slugs: ['custom-a'])
    ..workout('here', slugs: ['custom-a']);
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
        if (isInBackup) await setUpSync();
        await save();
        await harness.phoneHas(phone());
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
        final db = await harness.database;
        expect(await SyncStore.exists(db), isInBackup);
        expect(await db.getVersion(), DatabaseHelper.schemaVersion);
      });
    }
  }
}
