import 'package:sqflite/sqflite.dart';
import '../../models/typedefs.dart';
import '../../models/user_data.dart';
import 'base_dao.dart';

class WeightEntryDao extends BaseDao<WeightEntry> {
  WeightEntryDao() : super('WeightEntryDao');

  @override
  String get tableName => 'WeightEntry';

  @override
  WeightEntry fromMap(Map<String, dynamic> map) {
    return WeightEntry(
      id: map['id'] as String,
      timestamp: DateTime.parse(map['timestamp'] as String),
      value: map['value'] as double,
    );
  }

  @override
  Map<String, dynamic> toMap(WeightEntry weightEntry) {
    return {
      'id': weightEntry.id,
      'timestamp': weightEntry.timestamp.toIso8601String(),
      'value': weightEntry.value,
    };
  }

  /// Get weight entries by user data ID
  Future<List<WeightEntry>> getWeightEntriesByUserId(
    UserDataId userDataId,
  ) async {
    final db = await database;
    logger.fine('Getting weight entries for user: $userDataId');
    try {
      final List<Map<String, dynamic>> maps = await db.query(
        tableName,
        where: 'userDataId = ?',
        whereArgs: [userDataId],
      );
      final entries = maps.map((map) => fromMap(map)).toList()
        ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
      logger.fine(
        'Found ${entries.length} weight entries for user: $userDataId',
      );
      return entries;
    } catch (e) {
      logger.severe('Failed to get weight entries for user $userDataId: $e');
      rethrow;
    }
  }

  /// Makes [entry] the only one of its local day that was entered in Zenith, and
  /// returns all entries of the user, oldest first. An entry of that day keeps
  /// its id.
  Future<List<WeightEntry>> replaceDay(
    UserDataId userDataId,
    WeightEntry entry,
  ) async {
    final db = await database;
    return db.transaction((txn) async {
      final rows = await txn.query(
        tableName,
        where: 'userDataId = ?',
        whereArgs: [userDataId],
      );
      final day = _dayOf(entry.timestamp);
      final entries = [for (final row in rows) fromMap(row)];
      final sameDay = [
        for (final old in entries)
          if (!old.isFromHealth && _dayOf(old.timestamp) == day) old,
      ];
      for (final old in sameDay) {
        await txn.delete(tableName, where: 'id = ?', whereArgs: [old.id]);
      }
      final saved = WeightEntry(
        id: sameDay.lastOrNull?.id ?? entry.id,
        timestamp: entry.timestamp,
        value: entry.value,
      );
      await txn.insert(tableName, {...toMap(saved), 'userDataId': userDataId});
      return [
        for (final old in entries)
          if (!sameDay.contains(old)) old,
        saved,
      ]..sort((a, b) => a.timestamp.compareTo(b.timestamp));
    });
  }

  /// Makes [entries] all there is of the local [day], and returns all entries of
  /// the user, oldest first.
  Future<List<WeightEntry>> putDay(
    UserDataId userDataId,
    DateTime day,
    List<WeightEntry> entries,
  ) async {
    final db = await database;
    await db.transaction((txn) async {
      final rows = await txn.query(
        tableName,
        where: 'userDataId = ?',
        whereArgs: [userDataId],
      );
      for (final old in rows.map(fromMap)) {
        if (_dayOf(old.timestamp) != _dayOf(day)) continue;
        await txn.delete(tableName, where: 'id = ?', whereArgs: [old.id]);
      }
      for (final entry in entries) {
        await txn.insert(tableName, {
          ...toMap(entry),
          'userDataId': userDataId,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
    return getWeightEntriesByUserId(userDataId);
  }

  /// Stores the weights [found] in the health app, removes the ones with the ids
  /// [gone], and returns all entries of the user, oldest first.
  Future<List<WeightEntry>> keepHealthWeights(
    UserDataId userDataId,
    List<WeightEntry> found, {
    Iterable<String> gone = const [],
  }) async {
    final db = await database;
    await db.transaction((txn) async {
      final batch = txn.batch();
      for (final id in gone) {
        batch.delete(tableName, where: 'id = ?', whereArgs: [id]);
      }
      for (final entry in found) {
        batch.insert(tableName, {
          ...toMap(entry),
          'userDataId': userDataId,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await batch.commit(noResult: true);
    });
    return getWeightEntriesByUserId(userDataId);
  }

  DateTime _dayOf(DateTime time) {
    final local = time.toLocal();
    return DateTime(local.year, local.month, local.day);
  }

  /// Add a weight entry for a user
  Future<int> addWeightEntryForUser(
    UserDataId userDataId,
    WeightEntry weightEntry,
  ) async {
    final db = await database;
    final map = toMap(weightEntry);
    map['userDataId'] = userDataId; // Set the user ID
    logger.fine('Adding weight entry for user: $userDataId');
    try {
      final id = await db.insert(
        tableName,
        map,
        conflictAlgorithm: ConflictAlgorithm.abort,
      );
      logger.fine('Added weight entry with id: $id for user: $userDataId');
      return id;
    } catch (e) {
      logger.severe('Failed to add weight entry for user $userDataId: $e');
      rethrow;
    }
  }
}
