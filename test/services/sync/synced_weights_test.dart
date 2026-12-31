import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/database_helper.dart';
import 'package:zenith/services/sync/part.dart';
import 'package:zenith/services/sync/sync_store.dart';
import 'package:zenith/services/sync/synced_weights.dart';

import '../../helpers/test_database.dart';

void main() {
  useTestDatabase();

  test('says nothing while phones do not sync', () async {
    expect(await readSyncedWeights(await DatabaseHelper().database), isNull);
  });

  test('knows what others deleted and what they wrote last', () async {
    final db = await DatabaseHelper().database;
    await SyncStore.create(db);
    // This phone had another writer id before.
    final (old, own, other) = ('a' * 16, 'b' * 16, 'c' * 16);
    await SyncStore.write(db, SyncValue.writer, own);
    await SyncStore.write(db, SyncValue.writers, '$old,$own');
    Part by(String writer, String? value) =>
        Part('000000001-0000-$writer', value);
    const weight = '{"timestamp":"2026-01-02T08:00:00.000","value":80.0}';
    await SyncStore.writeBook(db, {
      'weight/old': by(old, weight),
      'weight/own': by(own, weight),
      'weight/other': by(other, weight),
      'weight/gone': by(other, null),
      'weight/goneHere': by(own, null),
      'workout/x': by(other, null),
    });
    final synced = await readSyncedWeights(db);
    expect(synced!.deleted, {'gone', 'goneHere'});
    expect(synced.ofOthers, {'other': DateTime(2026, 1, 2, 8)});
  });
}
