import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import 'part_key.dart';
import 'stamp.dart';
import 'sync_schema.dart';
import 'sync_store.dart';

/// What the health app has to know of the other phones: the ids of the body
/// weights that are [deleted] on one of them, which it must not bring back, and
/// those that another one wrote last, with their time. If a weight has another
/// time by now, it was changed on this phone since.
// policy: allow-public-api what the health sync asks for.
typedef SyncedWeights = ({Set<String> deleted, Map<String, DateTime> ofOthers});

/// Null while phones do not sync.
// policy: allow-public-api what the health sync asks for.
Future<SyncedWeights?> readSyncedWeights(DatabaseExecutor db) async {
  if (!await SyncStore.exists(db)) return null;
  final values = await SyncStore.readValues(db);
  final own = {...?values[SyncValue.writers]?.split(',')};
  final deleted = <String>{};
  final ofOthers = <String, DateTime>{};
  for (final row in await db.query(
    SyncStore.parts,
    columns: ['key', 'stamp', 'value'],
    where: "key LIKE '${weightTable.kind}/%'",
  )) {
    final id = wordsOf(row['key']! as String)[1];
    final value = row['value'] as String?;
    if (value == null) {
      deleted.add(id);
    } else if (!own.contains(Stamp.writerOf(row['stamp']! as String))) {
      final time = (jsonDecode(value) as Map)['timestamp'];
      if (DateTime.tryParse('$time') case final time?) ofOthers[id] = time;
    }
  }
  return (deleted: deleted, ofOthers: ofOthers);
}
