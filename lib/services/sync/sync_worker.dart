import 'dart:async';
import 'dart:isolate';

import 'package:logging/logging.dart';
import 'package:sqflite/sqflite.dart';

import '../../data/exercise_pictures.dart';
import '../secret_store.dart';
import 'book_lock.dart';
import 'crypt.dart';
import 'new_id.dart';
import 'phone_folders.dart';
import 'phone_google.dart';
import 'safety_copies.dart';
import 'sync_engine.dart';
import 'sync_secrets.dart';
import 'worker_database.dart';

/// Something that a worker does. It is sent to it, so it may hold nothing but
/// plain values.
// policy: allow-public-api what a worker is given.
typedef SyncWork<T> = Future<T> Function(WorkerTools tools);

/// How it is with the app at one moment.
// policy: allow-public-api what a worker is told between its steps.
typedef Moment = ({bool isWorkoutRunning, bool mayShow});

/// What a worker needs from the app. All of it is used in the isolate of the
/// app.
// policy: allow-public-api every one is replaced in a test.
final class WorkerNeeds {
  const WorkerNeeds({
    required this.database,
    required this.secrets,
    required this.moment,
    required this.now,
    required this.phone,
    required this.app,
    this.documents,
    this.onShown,
    this.folders = const PhoneFoldersService(),
    this.google = const PhoneGoogleService(),
  });

  final Future<Database> Function() database;
  final SecretStore secrets;
  final Moment Function() moment;
  final DateTime Function() now;

  /// The name of the phone, for the person.
  final String phone;
  final String app;

  /// The folder of the app, with its pictures.
  final String? documents;
  final Future<void> Function()? onShown;
  final PhoneFolders folders;
  final PhoneGoogle google;
}

/// Does the work of the sync in an isolate of its own, as reading and packing
/// years of training takes far longer than a frame. The database, the secrets
/// and the stores stay with the app, which is asked for each of them.
// policy: allow-public-api the one way the app calls the sync.
final class SyncWorker {
  SyncWorker(this._needs, {this.isApart = true});

  final Future<WorkerNeeds> Function() _needs;

  /// False does all in the isolate of the app, for a test with a false clock.
  final bool isApart;

  final _busy = <_Desk>{};
  var _isClosed = false;

  /// How often an isolate was started.
  // policy: allow-public-api none may be there before the sync is set up.
  static var started = 0;

  /// Does [work] and returns what it came to. Throws what it throws, or
  /// [Abandoned] after [abandon] or if the worker is gone.
  Future<T> run<T>(SyncWork<T> work) async {
    if (_isClosed) throw const Abandoned();
    final desk = _Desk(await _needs());
    _busy.add(desk);
    try {
      return await (isApart ? _runApart(desk, work) : _runHere(desk, work));
    } finally {
      _busy.remove(desk);
      await desk.clear();
      desk.isDone.complete();
    }
  }

  /// Ends all work at once, whatever it waits for, and takes back what it has
  /// not finished. That is as if the app were closed, which no work minds.
  void abandon() {
    for (final desk in _busy) {
      desk.abandon();
    }
  }

  /// [abandon] for good. Nothing is begun afterwards.
  Future<void> close() async {
    _isClosed = true;
    abandon();
    while (_busy.isNotEmpty) {
      await _busy.first.isDone.future;
    }
  }

  Future<T> _runHere<T>(_Desk desk, SyncWork<T> work) =>
      work(WorkerTools._(_Start.of(desk), (job) => job(desk), desk.path));

  Future<T> _runApart<T>(_Desk desk, SyncWork<T> work) async {
    started++;
    final fromWorker = ReceivePort();
    final result = Completer<T>();
    SendPort? toWorker;
    Future<void> answer(int id, _Job job) async {
      Object? message;
      try {
        message = _Answer(id, await job(desk));
      } catch (error, stackTrace) {
        message = _Refusal(id, error, stackTrace);
      }
      _send(toWorker!, message, orElse: _Refusal(id, const Abandoned(), null));
    }

    fromWorker.listen((message) {
      switch (message) {
        case final SendPort port:
          toWorker = port;
        case _Question(:final id, :final job):
          unawaited(answer(id, job));
        case _Note():
          message.log();
        case _Answer(:final value):
          if (!result.isCompleted) result.complete(value as T);
        case _Refusal(:final error, :final stackTrace):
          if (!result.isCompleted) result.completeError(error, stackTrace);
        default:
          // It ended, or an error that nobody caught ended it.
          if (!result.isCompleted) {
            if (message is List) _logger.severe('A worker failed');
            result.completeError(const Abandoned());
          }
      }
    });
    try {
      final order = _Order<T>(
        work,
        fromWorker.sendPort,
        _Start.of(desk),
        await desk.path,
      );
      desk.isolate = await Isolate.spawn(
        _work<T>,
        order,
        onExit: fromWorker.sendPort,
        onError: fromWorker.sendPort,
        debugName: 'sync',
      );
      return await result.future;
    } finally {
      fromWorker.close();
    }
  }

  static final _logger = Logger('SyncWorker');
}

/// Not everything can be sent, such as an error of a plugin.
void _send(SendPort port, Object message, {required Object orElse}) {
  try {
    port.send(message);
  } on ArgumentError {
    port.send(orElse);
  }
}

/// Where the app does what a worker asks for.
final class _Desk {
  _Desk(this.needs) : _data = DatabaseHost(needs.database);

  final WorkerNeeds needs;
  final isDone = Completer<void>();
  final DatabaseHost _data;
  final _files = <DatabaseHost>[];
  final _opened = <Database>[];

  late final Future<String> path = needs.database().then((db) => db.path);

  Isolate? _isolate;
  var _isAbandoned = false;

  set isolate(Isolate isolate) {
    _isolate = isolate;
    if (_isAbandoned) abandon();
  }

  void abandon() {
    _isAbandoned = true;
    for (final host in [_data, ..._files]) {
      host.abandon();
    }
    _isolate?.kill(priority: Isolate.immediate);
  }

  DatabaseHost hostOf(int? file) => file == null ? _data : _files[file];

  Future<int> open(String path) async {
    final db = await openDatabase(path, singleInstance: false);
    _opened.add(db);
    _files.add(DatabaseHost(() async => db));
    return _files.length - 1;
  }

  Future<void> close(int file) => _opened[file].close();

  /// What a worker that ended too early left open.
  Future<void> clear() async {
    abandon();
    for (final db in _opened) {
      if (db.isOpen) await db.close();
    }
  }

  Future<CopyKeeper> get copies async =>
      SafetyCopies.of((await needs.database()).path);
}

/// Something that the app does for a worker. It is sent, so it holds plain
/// values only.
typedef _Job = Future<Object?> Function(_Desk desk);

final class _Question {
  const _Question(this.id, this.job);
  final int id;
  final _Job job;
}

final class _Answer {
  const _Answer(this.id, this.value);
  final int id;
  final Object? value;
}

final class _Refusal {
  const _Refusal(this.id, this.error, this.stackTrace);
  final int id;
  final Object error;
  final StackTrace? stackTrace;
}

/// The log of an isolate is its own.
final class _Note {
  _Note(LogRecord record)
    : _level = record.level,
      _name = record.loggerName,
      _message = record.message;

  final Level _level;
  final String _name;
  final String _message;

  void log() => Logger(_name).log(_level, _message);
}

/// What does not change while a worker is at it.
final class _Start {
  const _Start._(this.moment, this.ahead, this.phone, this.app, this.documents);

  static _Start of(_Desk desk) => _Start._(
    desk.needs.moment(),
    desk.needs.now().difference(DateTime.now()),
    desk.needs.phone,
    desk.needs.app,
    desk.needs.documents,
  );

  final Moment moment;

  /// How far the clock of the app is ahead of that of the phone, in a test.
  final Duration ahead;
  final String phone;
  final String app;
  final String? documents;
}

final class _Order<T> {
  const _Order(this.work, this.port, this.start, this.path);
  final SyncWork<T> work;
  final SendPort port;
  final _Start start;
  final String path;
}

Future<void> _work<T>(_Order<T> order) async {
  final port = order.port;
  final fromApp = ReceivePort();
  port.send(fromApp.sendPort);
  Logger.root.onRecord.listen((record) => port.send(_Note(record)));
  final open = <int, Completer<Object?>>{};
  var count = 0;
  fromApp.listen((message) {
    switch (message) {
      case _Answer(:final id, :final value):
        open.remove(id)?.complete(value);
      case _Refusal(:final id, :final error, :final stackTrace):
        open.remove(id)?.completeError(error, stackTrace);
    }
  });
  Future<Object?> ask(_Job job) {
    final id = count++;
    final answer = open[id] = Completer<Object?>();
    port.send(_Question(id, job));
    return answer.future;
  }

  Object last;
  try {
    final tools = WorkerTools._(order.start, ask, Future.value(order.path));
    last = _Answer(0, await order.work(tools));
  } catch (error, stackTrace) {
    last = _Refusal(0, error, stackTrace);
  }
  fromApp.close();
  _send(port, last, orElse: const _Refusal(0, Abandoned(), null));
}

/// All that a worker works with.
// policy: allow-public-api given to a [SyncWork].
final class WorkerTools {
  WorkerTools._(this._start, this._ask, this._path) : _moment = _start.moment;

  final _Start _start;
  final Future<Object?> Function(_Job job) _ask;
  final Future<String> _path;
  Moment _moment;

  late final SyncSecrets secrets = SyncSecrets(_AskedSecrets(_ask));

  late final PhoneFolders folders = _AskedFolders(_ask);

  late final PhoneGoogle google = _AskedGoogle(_ask);

  late final SyncSurroundings around = SyncSurroundings(
    database: () async => _databaseOf(null, await _path),
    identity: secrets,
    seal: _sealOf,
    now: () => DateTime.now().add(_start.ahead),
    newId: newSyncId,
    phone: _start.phone,
    app: _start.app,
    isWorkoutRunning: () => _moment.isWorkoutRunning,
    mayShow: () => _moment.mayShow,
    pictures: _start.documents == null
        ? null
        : () async => ExercisePictures(documents: _start.documents),
    onShown: () => _ask(_show),
    onStep: ({required isInTransaction}) => _look(),
    copies: (_) => _AskedCopies(_ask),
    openFile: (path) async =>
        _databaseOf((await _ask(_openFile(path)))! as int, path),
  );

  /// How it is with the app is asked each time, as it can change at any moment.
  Future<void> _look() async {
    _moment = (await _ask(_momentOf))! as Moment;
  }

  Future<BookSeal?> _sealOf(String book, BookLock lock) async {
    final key = await secrets.bookKey(book);
    return key == null ? null : BookSeal(Crypt(), key, lock);
  }

  WorkerDatabase _databaseOf(int? file, String path) => WorkerDatabase(
    (number, work) => _ask(_do(file, number, work)),
    (number, {required keeps}) => _ask(_end(file, number, keeps: keeps)),
    path,
    onClose: file == null ? null : () => _ask(_close(file)),
  );
}

final class _AskedSecrets implements SecretStore {
  const _AskedSecrets(this._ask);
  final Future<Object?> Function(_Job job) _ask;

  @override
  Future<String?> read(String name) async =>
      await _ask(_readSecret(name)) as String?;
  @override
  Future<void> write(String name, String? value) =>
      _ask(_writeSecret(name, value));
  @override
  Future<void> clear() => _ask(_clearSecrets);
}

final class _AskedFolders implements PhoneFolders {
  const _AskedFolders(this._ask);
  final Future<Object?> Function(_Job job) _ask;

  /// Only the page does that.
  @override
  Future<PickedFolder?> pick() => throw UnsupportedError('not in a worker');
  @override
  Future<FolderListing> list(String bookmark) async =>
      (await _ask(_listFolder(bookmark)))! as FolderListing;
  @override
  Future<void> read(String bookmark, String name, String to) =>
      _ask(_readFolder(bookmark, name, to));
  @override
  Future<void> write(String bookmark, String name, String from) =>
      _ask(_writeFolder(bookmark, name, from));
  @override
  Future<void> delete(String bookmark, String name) =>
      _ask(_deleteFolder(bookmark, name));
}

final class _AskedGoogle implements PhoneGoogle {
  const _AskedGoogle(this._ask);
  final Future<Object?> Function(_Job job) _ask;

  /// Only the page does that.
  @override
  Future<String?> ask(String scope) =>
      throw UnsupportedError('not in a worker');
  @override
  Future<String> token(String scope, String account, {String? refused}) async =>
      (await _ask(_googleToken(scope, account, refused)))! as String;
}

final class _AskedCopies implements CopyKeeper {
  const _AskedCopies(this._ask);
  final Future<Object?> Function(_Job job) _ask;

  @override
  Future<String> make() async => (await _ask(_makeCopy))! as String;
  @override
  Future<void> remove(String name) => _ask(_removeCopy(name));
  @override
  Future<void> thin() => _ask(_thinCopies);
}

// Each of these is sent, or makes a function that is and that holds its own
// parameters and nothing else.

Future<Object?> _momentOf(_Desk desk) async => desk.needs.moment();

Future<Object?> _show(_Desk desk) async {
  await desk.needs.onShown?.call();
  return null;
}

_Job _openFile(String path) =>
    (desk) => desk.open(path);

_Job _close(int file) =>
    (desk) => desk.close(file);

_Job _do(int? file, int? number, DatabaseWork? work) =>
    (desk) => work == null
    ? desk.hostOf(file).begin()
    : desk.hostOf(file).run(number, work);

_Job _end(int? file, int number, {required bool keeps}) =>
    (desk) => desk.hostOf(file).end(number, keeps: keeps);

_Job _readSecret(String name) =>
    (desk) => desk.needs.secrets.read(name);

_Job _writeSecret(String name, String? value) =>
    (desk) => desk.needs.secrets.write(name, value);

Future<Object?> _clearSecrets(_Desk desk) => desk.needs.secrets.clear();

_Job _listFolder(String bookmark) =>
    (desk) => desk.needs.folders.list(bookmark);

_Job _readFolder(String bookmark, String name, String to) => (desk) async {
  await desk.needs.folders.read(bookmark, name, to);
  return null;
};

_Job _writeFolder(String bookmark, String name, String from) => (desk) async {
  await desk.needs.folders.write(bookmark, name, from);
  return null;
};

_Job _deleteFolder(String bookmark, String name) => (desk) async {
  await desk.needs.folders.delete(bookmark, name);
  return null;
};

_Job _googleToken(String scope, String account, String? refused) =>
    (desk) => desk.needs.google.token(scope, account, refused: refused);

Future<Object?> _makeCopy(_Desk desk) async => (await desk.copies).make();

_Job _removeCopy(String name) =>
    (desk) async => (await desk.copies).remove(name);

Future<Object?> _thinCopies(_Desk desk) async {
  await (await desk.copies).thin();
  return null;
}
