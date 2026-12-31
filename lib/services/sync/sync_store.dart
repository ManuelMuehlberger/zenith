import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../merge/merge_rows.dart';
import '../merge/read_rows.dart';
import 'part.dart';

/// What is known of a file in the place.
// policy: allow-public-api a row of the sync tables.
enum FileState {
  /// Sent by this phone, or about to be. It counts once it was read back.
  mine,

  /// Read and joined, or older than one that was.
  seen,

  /// Read and joined but for some parts, which this version could not read.
  partly,

  /// Damaged in the place, and not read again as long as it is the same.
  broken,

  /// Written by an app that is too new for this one.
  tooNew,

  /// Could not be read, or not all of it, by another version of the app. This
  /// one has not tried yet.
  untried,

  /// Deleted here. A place can still list it for a while.
  deleted,
}

// policy: allow-public-api a row of the sync tables.
final class SyncFile {
  const SyncFile(
    this.name,
    this.state, {
    this.size,
    this.isNew = false,
    this.holdsLost = false,
    this.day = 0,
  });

  final String name;
  final FileState state;

  /// In bytes, if the place said.
  final int? size;

  /// Had something new, and this phone did not send its book since. So this
  /// file has to stay in the place.
  final bool isNew;

  /// Holds a version of this phone that lost against one whose writer had not
  /// seen it. Such a file is kept for long.
  final bool holdsLost;

  /// When it was sent, read or deleted, see [SyncValue.day].
  final int day;

  SyncFile copyWith({
    FileState? state,
    int? size,
    bool? isNew,
    bool? holdsLost,
    int? day,
  }) => SyncFile(
    name,
    state ?? this.state,
    size: size ?? this.size,
    isNew: isNew ?? this.isNew,
    holdsLost: holdsLost ?? this.holdsLost,
    day: day ?? this.day,
  );
}

/// The single values of the sync.
// policy: allow-public-api the keys of the sync tables.
enum SyncValue {
  /// The person whose data this is.
  book,

  /// The locked key of the book, if there is a password. The key itself is
  /// never in the database.
  lock,

  /// The id this phone writes under, as the database knows it.
  writer,

  /// Every id this phone ever wrote under, separated by commas.
  writers,

  /// The latest stamp that was made or seen.
  latest,

  /// Is there while something was changed that is in no file yet.
  unsent,

  /// Is there while the book may have something that is not in the tables.
  toShow,

  /// Counts the changes, to see whether one was made while a file was sent.
  changes,

  /// The last file of this phone that was read back.
  verified,

  /// Is there while a person has to say whether what is gone on this phone was
  /// meant to be deleted.
  asksHere,

  /// The same for what is gone on another phone.
  asksElsewhere,

  /// The format and the version of the app that last ran.
  version,

  /// Is there while the phone does not give out its secrets: since when, and in
  /// how many runs.
  shut,

  /// On how many days this phone sent something, and the date of the last one.
  /// The files are aged by that, as a clock can be wrong.
  day,

  /// The names of the other phones by their id, as JSON.
  phones,

  /// Where the data of this phone is kept as it was before it joined.
  safetyCopy,

  /// When this phone last had all in the place, in milliseconds.
  savedAt,

  /// Is there while nothing more is tried before a person did something, and
  /// says why.
  stopped,

  /// Is there while a person has turned the sync off. All else stays, so that
  /// the phone can go on from there like one that was away.
  isOff,
}

/// What a thing had before it lost something, and when that was first seen.
// policy: allow-public-api a row of the sync tables.
typedef Loss = ({DateTime time, List<int> before});

/// The tables of the sync, in the same database as the data, so that both
/// change together. They are made when the sync is first set up. A phone that
/// never does has the same schema as one of an app without a sync.
// policy: allow-public-api the only reader and writer of these tables.
abstract final class SyncStore {
  static const parts = 'SyncPart';
  static const shown = 'SyncShown';
  static const files = 'SyncFile';
  static const values = 'SyncValue';
  static const losses = 'SyncLoss';

  /// Each part of an answer goes through the app and must not hold up a frame.
  // policy: allow-public-api also for the tables of the app.
  static const rowsAtOnce = 500;

  // policy: allow-public-api what every copy of the data has to do without.
  static const tables = [parts, shown, files, losses, values];

  static Future<bool> exists(DatabaseExecutor db) async {
    final rows = await db.rawQuery(
      "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = ?",
      [values],
    );
    return rows.isNotEmpty;
  }

  /// The person whose data was synced here when the sync was turned off, or null.
  static Future<String?> turnedOffBook(DatabaseExecutor db) async {
    if (!await exists(db)) return null;
    final values = await readValues(db);
    return values.containsKey(SyncValue.isOff) ? values[SyncValue.book] : null;
  }

  /// Makes room for another start. Only what was turned off may go.
  static Future<void> dropTurnedOff(DatabaseExecutor db) async {
    if (!await exists(db)) return;
    if (await turnedOffBook(db) == null) {
      throw StateError('The sync is already on');
    }
    await drop(db);
  }

  static Future<void> create(DatabaseExecutor db) async {
    for (final sql in [
      'CREATE TABLE IF NOT EXISTS $parts (key TEXT PRIMARY KEY, '
          'stamp TEXT NOT NULL, value TEXT, over TEXT)',
      'CREATE TABLE IF NOT EXISTS $shown (key TEXT PRIMARY KEY, '
          'value TEXT NOT NULL)',
      'CREATE TABLE IF NOT EXISTS $files (name TEXT PRIMARY KEY, '
          'state TEXT NOT NULL, size INTEGER, isNew INTEGER NOT NULL, '
          'holdsLost INTEGER NOT NULL, day INTEGER NOT NULL)',
      'CREATE TABLE IF NOT EXISTS $losses (side TEXT, key TEXT, '
          'time INTEGER NOT NULL, before TEXT NOT NULL, '
          'PRIMARY KEY (side, key))',
      'CREATE TABLE IF NOT EXISTS $values (key TEXT PRIMARY KEY, '
          'value TEXT NOT NULL)',
    ]) {
      await db.execute(sql);
    }
  }

  static Future<void> drop(DatabaseExecutor db) async {
    for (final table in tables) {
      await db.execute('DROP TABLE IF EXISTS $table');
    }
  }

  /// Whether the closed database at [path] has the tables.
  static Future<bool> isIn(String path) async {
    final db = await openDatabase(path, readOnly: true, singleInstance: false);
    try {
      return await exists(db);
    } finally {
      await db.close();
    }
  }

  /// Takes the tables out of the copy at [path], which nobody has open. A copy
  /// can end up on any phone, and would go on there as if it were this one.
  /// Returns whether there were any.
  static Future<bool> dropFrom(String path) async {
    final db = await openDatabase(path, singleInstance: false);
    try {
      if (!await exists(db)) return false;
      await db.transaction(drop);
      // They are as large as all of the data.
      await db.execute('VACUUM');
      return true;
    } finally {
      await db.close();
    }
  }

  static Future<List<Row>> _rowsOf(DatabaseExecutor db, String table) =>
      readTable(db, table, partSize: rowsAtOnce);

  static Future<Book> readBook(DatabaseExecutor db) async => {
    for (final row in await _rowsOf(db, parts))
      row['key']! as String: Part(
        row['stamp']! as String,
        row['value'] as String?,
        over: row['over'] as String?,
      ),
  };

  static Future<void> writeBook(DatabaseExecutor db, Book changes) async {
    final batch = db.batch();
    for (final MapEntry(:key, value: part) in changes.entries) {
      batch.insert(parts, {
        'key': key,
        'stamp': part.stamp,
        'value': part.value,
        'over': part.over,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await batch.commit(noResult: true);
  }

  static Future<Map<String, String>> readShown(DatabaseExecutor db) async => {
    for (final row in await _rowsOf(db, shown))
      row['key']! as String: row['value']! as String,
  };

  /// Writes what differs between [before] and [now].
  static Future<void> writeShown(
    DatabaseExecutor db,
    Map<String, String> before,
    Map<String, String> now,
  ) async {
    final batch = db.batch();
    for (final key in before.keys) {
      if (now.containsKey(key)) continue;
      batch.delete(shown, where: 'key = ?', whereArgs: [key]);
    }
    for (final MapEntry(:key, :value) in now.entries) {
      if (before[key] == value) continue;
      batch.insert(shown, {
        'key': key,
        'value': value,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await batch.commit(noResult: true);
  }

  static Future<Map<String, SyncFile>> readFiles(DatabaseExecutor db) async {
    final states = FileState.values.asNameMap();
    return {
      for (final row in await db.query(files))
        // Another version of the app may know more states.
        if (states[row['state']] case final state?)
          row['name']! as String: SyncFile(
            row['name']! as String,
            state,
            size: row['size'] as int?,
            isNew: row['isNew'] == 1,
            holdsLost: row['holdsLost'] == 1,
            day: row['day']! as int,
          ),
    };
  }

  static Future<void> writeFile(DatabaseExecutor db, SyncFile file) =>
      db.insert(files, {
        'name': file.name,
        'state': file.state.name,
        'size': file.size,
        'isNew': file.isNew ? 1 : 0,
        'holdsLost': file.holdsLost ? 1 : 0,
        'day': file.day,
      }, conflictAlgorithm: ConflictAlgorithm.replace);

  static Future<void> forgetFile(DatabaseExecutor db, String name) =>
      db.delete(files, where: 'name = ?', whereArgs: [name]);

  // policy: allow-public-api the page names the phones.
  static Map<String, String> phonesIn(Map<SyncValue, String> values) =>
      (jsonDecode(values[SyncValue.phones] ?? '{}') as Map)
          .cast<String, String>();

  /// The number in [SyncValue.day].
  static int dayIn(Map<SyncValue, String> values) =>
      int.parse(values[SyncValue.day]?.split(' ').first ?? '0');

  /// Lets this version of the app try the files that another one could not read.
  static Future<void> tryFilesAgain(DatabaseExecutor db) async {
    const states = [FileState.broken, FileState.tooNew, FileState.partly];
    for (final state in states) {
      await db.update(
        files,
        {'state': FileState.untried.name},
        where: 'state = ?',
        whereArgs: [state.name],
      );
    }
  }

  static Future<Map<String, Loss>> readLosses(
    DatabaseExecutor db,
    String side,
  ) async => {
    for (final row in await db.query(
      losses,
      where: 'side = ?',
      whereArgs: [side],
    ))
      row['key']! as String: (
        time: DateTime.fromMillisecondsSinceEpoch(row['time']! as int),
        before: [
          for (final count in '${row['before']}'.split(',')) int.parse(count),
        ],
      ),
  };

  /// Replaces all losses of [side].
  static Future<void> writeLosses(
    DatabaseExecutor db,
    String side,
    Map<String, Loss> now,
  ) async {
    final batch = db.batch()
      ..delete(losses, where: 'side = ?', whereArgs: [side]);
    for (final MapEntry(:key, value: loss) in now.entries) {
      batch.insert(losses, {
        'side': side,
        'key': key,
        'time': loss.time.millisecondsSinceEpoch,
        'before': loss.before.join(','),
      });
    }
    await batch.commit(noResult: true);
  }

  static Future<Map<SyncValue, String>> readValues(DatabaseExecutor db) async {
    final keys = SyncValue.values.asNameMap();
    return {
      for (final row in await db.query(values))
        ?keys[row['key']]: row['value']! as String,
    };
  }

  static Future<void> write(
    DatabaseExecutor db,
    SyncValue key,
    Object? value,
  ) => value == null
      ? db.delete(values, where: 'key = ?', whereArgs: [key.name])
      : db.insert(values, {
          'key': key.name,
          'value': '$value',
        }, conflictAlgorithm: ConflictAlgorithm.replace);
}
