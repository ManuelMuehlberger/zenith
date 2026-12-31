import 'dart:async';

import 'package:sqflite/sqflite.dart';

/// Something to do with a database. It is sent to the isolate that has the
/// database open, so it may hold nothing but plain values.
// policy: allow-public-api what a worker sends.
typedef DatabaseWork = Future<Object?> Function(DatabaseExecutor db);

/// The app needs the database for itself, or the worker is gone. What was done
/// since the last transaction is taken back.
// policy: allow-public-api a run that ends like this goes on another time.
final class Abandoned implements Exception {
  const Abandoned();
  @override
  String toString() => 'Abandoned';
}

/// Lets a worker use the database of the app, which stays open where it is.
/// Two isolates with one open database could take back the changes of each
/// other, and two open files could shut each other out.
///
/// A transaction of the worker is a real one here. The app can end it at any
/// moment, and it ends if the worker does.
// policy: allow-public-api the side of the app.
final class DatabaseHost {
  DatabaseHost(this._database);

  final Future<Database> Function() _database;
  final _open = <int, _Hosted>{};
  var _count = 0;
  var _isAbandoned = false;

  /// Does [work] in the open transaction [number], or outside of any.
  Future<Object?> run(int? number, DatabaseWork work) async {
    if (number == null) {
      if (_isAbandoned) throw const Abandoned();
      return work(await _database());
    }
    final hosted = _open[number] ?? (throw const Abandoned());
    final result = await work(hosted.txn);
    // Ended while it waited.
    if (!_open.containsKey(number)) throw const Abandoned();
    return result;
  }

  /// Begins a transaction and returns its number.
  Future<int> begin() async {
    final db = await _database();
    final number = ++_count;
    final hosted = _Hosted();
    hosted.isOver = db.transaction((txn) async {
      if (_isAbandoned) throw const Abandoned();
      hosted.txn = txn;
      _open[number] = hosted;
      hosted.isBegun.complete();
      if (!await hosted.keeps.future) throw const _TakenBack();
    });
    unawaited(
      hosted.isOver.then<void>(
        (_) => _open.remove(number),
        onError: (Object error, StackTrace stackTrace) {
          _open.remove(number);
          if (hosted.isBegun.isCompleted) return;
          hosted.isBegun.completeError(error, stackTrace);
        },
      ),
    );
    await hosted.isBegun.future;
    return number;
  }

  /// Ends the transaction [number]. If it [keeps] what was done, that counts
  /// once this is over.
  Future<void> end(int number, {required bool keeps}) async {
    final hosted = _open[number];
    if (hosted == null || hosted.keeps.isCompleted) throw const Abandoned();
    hosted.keeps.complete(keeps);
    try {
      await hosted.isOver;
    } on _TakenBack {
      // As it was asked for.
    }
  }

  /// Takes back what is not done, at once. Nothing more is taken.
  void abandon() {
    _isAbandoned = true;
    for (final MapEntry(key: number, value: hosted) in {..._open}.entries) {
      if (hosted.keeps.isCompleted) continue;
      _open.remove(number);
      hosted.keeps.complete(false);
    }
  }
}

final class _TakenBack implements Exception {
  const _TakenBack();
}

final class _Hosted {
  late final Transaction txn;
  final isBegun = Completer<void>();
  final keeps = Completer<bool>();
  late final Future<void> isOver;
}

/// The database of the app as a worker sees it. Only what the sync needs is
/// there.
// policy: allow-public-api the side of the worker.
final class WorkerDatabase extends _WorkerExecutor implements Database {
  WorkerDatabase(super._ask, this._end, this.path, {this.onClose});

  final Future<void> Function(int number, {required bool keeps}) _end;

  /// Null for the one that the app goes on with.
  final Future<void> Function()? onClose;

  @override
  Future<void> close() =>
      (onClose ?? (throw UnsupportedError('The app needs it')))();

  @override
  final String path;

  @override
  Future<T> transaction<T>(
    Future<T> Function(Transaction txn) action, {
    bool? exclusive,
  }) async {
    final number = (await _ask(null, null))! as int;
    final T result;
    try {
      result = await action(_WorkerTransaction(_ask, number));
    } catch (_) {
      try {
        await _end(number, keeps: false);
      } on Abandoned {
        // It is taken back already.
      }
      rethrow;
    }
    await _end(number, keeps: true);
    return result;
  }

  @override
  Batch batch() => throw UnsupportedError('Only within a transaction');
}

/// Sends [work] for the transaction [number], or asks for a new transaction.
// policy: allow-public-api how a worker reaches the database.
typedef AskDatabase = Future<Object?> Function(int? number, DatabaseWork? work);

final class _WorkerTransaction extends _WorkerExecutor implements Transaction {
  _WorkerTransaction(super._ask, int super._number);

  @override
  Batch batch() => _WorkerBatch(_do);
}

abstract base class _WorkerExecutor implements DatabaseExecutor {
  _WorkerExecutor(this._ask, [this._number]);

  final AskDatabase _ask;
  final int? _number;

  Future<Object?> _do(DatabaseWork work) => _ask(_number, work);

  @override
  Future<void> execute(String sql, [List<Object?>? arguments]) =>
      _do(_execute(sql, arguments));

  @override
  Future<List<Map<String, Object?>>> rawQuery(
    String sql, [
    List<Object?>? arguments,
  ]) async => _rowsOf(await _do(_rawQuery(sql, arguments)));

  @override
  Future<List<Map<String, Object?>>> query(
    String table, {
    bool? distinct,
    List<String>? columns,
    String? where,
    List<Object?>? whereArgs,
    String? groupBy,
    String? having,
    String? orderBy,
    int? limit,
    int? offset,
  }) async {
    _refuse([distinct, groupBy, having, offset]);
    return _rowsOf(
      await _do(_query(table, columns, where, whereArgs, orderBy, limit)),
    );
  }

  static List<Map<String, Object?>> _rowsOf(Object? answer) =>
      answer! as List<Map<String, Object?>>;

  @override
  Future<int> insert(
    String table,
    Map<String, Object?> values, {
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
  }) async {
    _refuse([nullColumnHack]);
    return (await _do(_insert(table, values, conflictAlgorithm)))! as int;
  }

  @override
  Future<int> update(
    String table,
    Map<String, Object?> values, {
    String? where,
    List<Object?>? whereArgs,
    ConflictAlgorithm? conflictAlgorithm,
  }) async {
    _refuse([conflictAlgorithm]);
    return (await _do(_update(table, values, where, whereArgs)))! as int;
  }

  @override
  Future<int> delete(
    String table, {
    String? where,
    List<Object?>? whereArgs,
  }) async => (await _do(_delete(table, where, whereArgs)))! as int;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName}');
}

/// Collects its work and sends it in pieces, so that the app is never busy for
/// long.
final class _WorkerBatch implements Batch {
  _WorkerBatch(this._do);

  final Future<Object?> Function(DatabaseWork work) _do;
  final _work = <void Function(Batch batch)>[];

  static const _mostAtOnce = 200;

  @override
  int get length => _work.length;

  @override
  void insert(
    String table,
    Map<String, Object?> values, {
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
  }) {
    _refuse([nullColumnHack]);
    _work.add(_batchInsert(table, values, conflictAlgorithm));
  }

  @override
  void update(
    String table,
    Map<String, Object?> values, {
    String? where,
    List<Object?>? whereArgs,
    ConflictAlgorithm? conflictAlgorithm,
  }) {
    _refuse([conflictAlgorithm]);
    _work.add(_batchUpdate(table, values, where, whereArgs));
  }

  @override
  void delete(String table, {String? where, List<Object?>? whereArgs}) =>
      _work.add(_batchDelete(table, where, whereArgs));

  @override
  Future<List<Object?>> commit({
    bool? exclusive,
    bool? noResult,
    bool? continueOnError,
  }) async {
    for (var i = 0; i < _work.length; i += _mostAtOnce) {
      final end = i + _mostAtOnce;
      await _do(
        _commit(_work.sublist(i, end < _work.length ? end : _work.length)),
      );
    }
    _work.clear();
    return const [];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName}');
}

/// Nothing may be left out without a word.
void _refuse(List<Object?> unknown) {
  if (unknown.any((one) => one != null)) throw UnsupportedError('Not sent on');
}

// Each of these makes a function that holds its own parameters and nothing
// else, as all that it holds is sent along.

DatabaseWork _execute(String sql, List<Object?>? arguments) =>
    (db) => db.execute(sql, arguments);

DatabaseWork _rawQuery(String sql, List<Object?>? arguments) =>
    (db) => db.rawQuery(sql, arguments);

DatabaseWork _query(
  String table,
  List<String>? columns,
  String? where,
  List<Object?>? whereArgs,
  String? orderBy,
  int? limit,
) =>
    (db) => db.query(
      table,
      columns: columns,
      where: where,
      whereArgs: whereArgs,
      orderBy: orderBy,
      limit: limit,
    );

DatabaseWork _insert(
  String table,
  Map<String, Object?> values,
  ConflictAlgorithm? conflict,
) =>
    (db) => db.insert(table, values, conflictAlgorithm: conflict);

DatabaseWork _update(
  String table,
  Map<String, Object?> values,
  String? where,
  List<Object?>? whereArgs,
) =>
    (db) => db.update(table, values, where: where, whereArgs: whereArgs);

DatabaseWork _delete(String table, String? where, List<Object?>? whereArgs) =>
    (db) => db.delete(table, where: where, whereArgs: whereArgs);

void Function(Batch) _batchInsert(
  String table,
  Map<String, Object?> values,
  ConflictAlgorithm? conflict,
) =>
    (batch) => batch.insert(table, values, conflictAlgorithm: conflict);

void Function(Batch) _batchUpdate(
  String table,
  Map<String, Object?> values,
  String? where,
  List<Object?>? whereArgs,
) =>
    (batch) => batch.update(table, values, where: where, whereArgs: whereArgs);

void Function(Batch) _batchDelete(
  String table,
  String? where,
  List<Object?>? whereArgs,
) =>
    (batch) => batch.delete(table, where: where, whereArgs: whereArgs);

DatabaseWork _commit(List<void Function(Batch)> work) => (db) async {
  final batch = db.batch();
  for (final one in work) {
    one(batch);
  }
  await batch.commit(noResult: true);
  return null;
};
