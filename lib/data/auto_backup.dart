import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';

import '../domain/auto_backup.dart';
import '../domain/stores.dart';
import '../services/database_helper.dart';
import '../services/secret_store.dart';
import '../services/sync/book_lock.dart';
import '../services/sync/brake.dart';
import '../services/sync/cloud_sign_in.dart';
import '../services/sync/earlier_days.dart';
import '../services/sync/file_name.dart';
import '../services/sync/new_id.dart';
import '../services/sync/phone_book.dart';
import '../services/sync/phone_folder_place.dart';
import '../services/sync/phone_folders.dart';
import '../services/sync/phone_google.dart';
import '../services/sync/place.dart';
import '../services/sync/safety_copies.dart';
import '../services/sync/sync_engine.dart';
import '../services/sync/sync_jobs.dart';
import '../services/sync/sync_secrets.dart';
import '../services/sync/sync_store.dart';
import '../services/sync/sync_switch.dart';
import '../services/sync/sync_worker.dart';
import '../services/sync/worker_engine.dart';
import 'auto_backup_setup.dart';
import 'serial_queue.dart';

/// What the automatic backup needs from the app around it.
// policy: allow-public-api every one is replaced in a test.
final class AutoBackupNeeds {
  const AutoBackupNeeds({
    required this.session,
    required this.isWorkoutRunning,
    required this.data,
    required this.reloadShown,
    required this.reloadAll,
    required this.openWritten,
    required this.goBackTo,
  });

  /// Tells when a workout begins and ends.
  final Listenable session;
  final bool Function() isWorkoutRunning;

  /// Tells when something was changed that has to be saved.
  final Listenable data;

  /// Reads what came from other phones.
  final Future<void> Function() reloadShown;

  /// Reads everything again.
  final Future<void> Function() reloadAll;

  /// Compares a backup that is written at a path with the data here.
  final Future<({BackupResult result, OpenBackup? backup})> Function(
    Future<void> Function(String path) write, {
    DateTime? savedAt,
  })
  openWritten;

  /// Replaces the data with the copy at a path.
  final Future<void> Function(String path) goBackTo;
}

/// The place that a login leads to. Null if it leads nowhere.
// policy: allow-public-api replaced in a test.
typedef PlaceOf = PlaceMaker? Function(SyncLogin login);

/// Runs the sync at the right moments and tells how it is going. Before a person
/// has set it up it does nothing at all: it only looks whether there is a table.
// policy: allow-public-api the AutoBackupStore of the real app.
class StoredAutoBackup extends ChangeNotifier implements AutoBackupStore {
  StoredAutoBackup(
    this.needs, {
    this.now = DateTime.now,
    SecretStore secrets = const SecretStoreService(),
    PlaceOf? placeOf,
    PhoneFolders? folders,
    CloudSignIn? clouds,
    this.isApart = true,
    this.hardness = const Hardness(),
  }) : _kept = secrets,
       folders =
           folders ?? (Platform.isIOS ? const PhoneFoldersService() : null),
       clouds = clouds ?? CloudSignIn.ofPhone() {
    this.placeOf =
        placeOf ?? (login) => SyncJobs.placeOf(login, apps: this.clouds.apps);
  }

  final AutoBackupNeeds needs;
  final Clock now;
  late final PlaceOf placeOf;
  final bool isApart;
  final Hardness hardness;

  /// Null on a phone where no folder can be picked for good.
  final PhoneFolders? folders;
  final CloudSignIn clouds;
  final SecretStore _kept;
  late final SyncSecrets secrets = SyncSecrets(_kept);
  final _logger = Logger('AutoBackup');

  /// Only one thing at a time touches the database or the server.
  final _queue = SerialQueue();
  late SyncWorker _worker = _newWorker();
  WorkerEngine? _engine;

  /// What the engine was made with.
  SyncLogin? _engineLogin;

  var _state = AutoBackupState.off;
  Map<SyncValue, String> _values = const {};
  List<SavingPhone> _phones = const [];
  SyncLogin? _login;
  AutoBackupIssue? _issue;
  BrakeQuestion? _question;
  SyncReport? _report;
  var _isBusy = false;
  var _canGoBack = false;
  var _isShowing = false;
  var _isDisposed = false;

  /// Something came that is not shown yet.
  var _waits = false;
  var _isListening = false;
  var _wasRunning = false;
  final _quiet = <ValueGetter<bool>>[];
  Timer? _timer;
  DateTime? _lastRun;

  // policy: allow-public-api the moments, for the tests.
  static const afterStart = Duration(seconds: 3);
  // policy: allow-public-api the moments, for the tests.
  static const afterWorkout = Duration(seconds: 2);

  /// So that a person who changes a plan is done first.
  // policy: allow-public-api the moments, for the tests.
  static const afterChange = Duration(seconds: 30);

  /// Changes one after the other are not each worth a file.
  // policy: allow-public-api the moments, for the tests.
  static const between = Duration(minutes: 5);

  /// After that long a look at the server is worth it, though nothing is new
  /// here.
  // policy: allow-public-api the moments, for the tests.
  static const old = Duration(minutes: 15);
  static const _atOnce = Duration(milliseconds: 300);

  @override
  AutoBackupState get state => _state;
  @override
  BackupPlace? get place => _login?.place;
  @override
  String? get placeName => switch (_login) {
    null => null,
    (place: BackupPlace.server, :final address, name: _, password: _) =>
      Uri.tryParse(
        address.contains('://') ? address : 'https://$address',
      )?.host,
    final login => login.name.isEmpty ? null : login.name,
  };

  @override
  bool get isOpen => _login?.address.startsWith('http://') ?? false;
  @override
  bool get isOnlyHere =>
      place == BackupPlace.folder &&
      PhoneFolderPlace.isOnlyHere(_login!.address);
  @override
  bool get hasPassword => _values.containsKey(SyncValue.lock);
  @override
  bool get isBusy => _isBusy;
  @override
  DateTime? get savedAt => switch (_values[SyncValue.savedAt]) {
    null => null,
    final text => DateTime.fromMillisecondsSinceEpoch(int.parse(text)),
  };
  @override
  bool get hasUnsaved => _values.containsKey(SyncValue.unsent);
  @override
  AutoBackupIssue? get issue => _issue;
  @override
  MuchDeleted? get question => _question == null ? null : askedOf(_question!);
  @override
  bool get needsUpdate => _report?.needsUpdate ?? false;
  @override
  int get damaged => _report?.damaged ?? 0;
  @override
  bool get hasOtherData => _report?.hasOtherBook ?? false;
  @override
  List<SavingPhone> get phones => _phones;
  @override
  bool get canGoBack => _canGoBack;
  @override
  bool get remembers =>
      _state == AutoBackupState.off && _values.containsKey(SyncValue.isOff);

  /// How the place is reached. Null while it is off.
  SyncLogin? get login => _login;

  /// The book of this phone, also while it is off.
  String? get book => _values[SyncValue.book];

  SyncWorker _newWorker() => SyncWorker(
    () async => WorkerNeeds(
      database: () => DatabaseHelper().database,
      secrets: _kept,
      moment: () => (
        isWorkoutRunning: needs.isWorkoutRunning(),
        mayShow: _quiet.any((isQuiet) => isQuiet()),
      ),
      now: now,
      phone: _phoneName,
      app: '${DatabaseHelper.schemaVersion}',
      documents: File(await DatabaseHelper().databasePath).parent.path,
      onShown: _show,
      folders: folders ?? const PhoneFoldersService(),
      google: clouds.google ?? const PhoneGoogleService(),
    ),
    isApart: isApart,
  );

  /// What another phone did is nothing that this one has to save.
  Future<void> _show() async {
    _isShowing = true;
    try {
      await needs.reloadShown();
    } finally {
      _isShowing = false;
    }
  }

  static final _phoneName = Platform.isIOS ? 'iPhone' : 'Android phone';

  SyncSurroundings get _around => SyncSurroundings(
    database: () => DatabaseHelper().database,
    identity: secrets,
    seal: (_, _) async => null,
    now: now,
    newId: newSyncId,
    phone: _phoneName,
    app: '${DatabaseHelper.schemaVersion}',
    isWorkoutRunning: needs.isWorkoutRunning,
    mayShow: () => false,
  );

  SyncSwitch get _switch =>
      SyncSwitch(_around, secrets, goBackTo: needs.goBackTo);

  /// Finds out whether it is on. Loading again means other data than before.
  /// Not in the queue, as that may be what waits for it.
  Future<void> load() async {
    final wasOn = _state != AutoBackupState.off;
    _timer?.cancel();
    _engine = null;
    if (!await SyncStore.exists(await DatabaseHelper().database)) {
      _forgetAll();
      // Else the phone is not asked for secrets that it does not have.
      if (wasOn) await _findReplaced();
      return _tell();
    }
    await _read();
    _listen();
    _soon(afterStart);
    _tell();
  }

  void _forgetAll() {
    _state = AutoBackupState.off;
    _values = const {};
    _phones = const [];
    _login = null;
    _issue = null;
    _question = null;
    _report = null;
    _canGoBack = false;
    _waits = false;
  }

  Future<void> _findReplaced() async {
    try {
      if (await _switch.status != SyncStatus.replaced) return;
      _login = await secrets.login();
      _state = AutoBackupState.replaced;
    } on SecretsUnavailable {
      // Nothing can be said then, and nothing is running.
    }
  }

  @override
  Future<void> look() async {
    // A page asks while it is built, and may not hear of a change then.
    await Future<void>.value();
    if (_state == AutoBackupState.off && !remembers) await _findReplaced();
    if (_state == AutoBackupState.on) await _read();
    _tell();
  }

  /// Reads what the tables of the sync say.
  Future<void> _read() async {
    final db = await DatabaseHelper().database;
    if (!await SyncStore.exists(db)) return;
    _values = await SyncStore.readValues(db);
    if (_values.containsKey(SyncValue.isOff)) {
      _state = AutoBackupState.off;
      _login = null;
      return;
    }
    _state = AutoBackupState.on;
    _phones = _phonesOf(await SyncStore.readFiles(db));
    _canGoBack = await _switch.safetyCopy != null;
    if (AutoBackupIssue.values.asNameMap()[_values[SyncValue.stopped]]
        case final stopped?) {
      _issue = stopped;
    }
    try {
      _login = await secrets.login();
    } on SecretsUnavailable {
      // The next run says so.
    }
  }

  List<SavingPhone> _phonesOf(Map<String, SyncFile> files) {
    final saved = <String, DateTime>{};
    for (final name in files.keys) {
      final file = StateName.parse(name);
      if (file == null) continue;
      final before = saved[file.writer];
      if (before == null || file.savedAt.isAfter(before)) {
        saved[file.writer] = file.savedAt;
      }
    }
    final own = {...?_values[SyncValue.writers]?.split(',')};
    final others = [
      for (final MapEntry(key: id, value: name) in SyncStore.phonesIn(
        _values,
      ).entries)
        if (!own.contains(id)) (name: name, savedAt: saved[id], isThis: false),
    ]..sort((a, b) => _timeOf(b).compareTo(_timeOf(a)));
    return [(name: _phoneName, savedAt: savedAt, isThis: true), ...others];
  }

  static DateTime _timeOf(SavingPhone phone) => phone.savedAt ?? DateTime(0);

  void _listen() {
    if (_isListening) return;
    _isListening = true;
    _wasRunning = needs.isWorkoutRunning();
    needs.session.addListener(_sessionChanged);
    needs.data.addListener(_dataChanged);
  }

  void _sessionChanged() {
    final isRunning = needs.isWorkoutRunning();
    if (isRunning == _wasRunning) return;
    _wasRunning = isRunning;
    // Logging a set never waits.
    if (isRunning) {
      _worker.abandon();
    } else {
      _soon(afterWorkout);
    }
  }

  void _dataChanged() {
    if (_isShowing || needs.isWorkoutRunning()) return;
    // Something else is waiting that is more urgent.
    if ((_timer?.isActive ?? false) && _wait < afterChange) return;
    final last = _lastRun;
    final rest = last == null ? Duration.zero : between - _since(last);
    _timer?.cancel();
    _soon(rest > afterChange ? rest : afterChange);
  }

  /// A clock that was set back must not hold it up.
  Duration _since(DateTime last) {
    final since = now().difference(last);
    return since.isNegative ? between : since;
  }

  void _soon(Duration wait) {
    if (_isDisposed || _state != AutoBackupState.on && !remembers) return;
    if ((_timer?.isActive ?? false) && _wait <= wait) return;
    _timer?.cancel();
    _wait = wait;
    _timer = Timer(wait, () => unawaited(_run()));
  }

  var _wait = Duration.zero;

  /// Notes what was changed if nothing else can be done.
  Future<void> _run({bool isByHand = false, BrakeAnswer? answer}) =>
      _queue.run(() async {
        if (_isDisposed || needs.isWorkoutRunning()) return;
        _timer?.cancel();
        final mayRun =
            _state == AutoBackupState.on &&
            (isByHand || !(_issue?.needsPerson ?? false));
        if (!mayRun) {
          await _note();
          await _read();
          return _tell();
        }
        _isBusy = true;
        _tell();
        try {
          await _runNow(isByHand: isByHand, answer: answer);
        } finally {
          _lastRun = now();
          _isBusy = false;
          await _read();
          _tell();
        }
      });

  Future<void> _note() async {
    if (_state != AutoBackupState.on && !remembers) return;
    try {
      await _worker.run(SyncJobs.note);
    } catch (error) {
      _logger.warning('Could not note changes: ${error.runtimeType}');
    }
  }

  Future<void> _runNow({required bool isByHand, BrakeAnswer? answer}) async {
    try {
      final engine = await _engineNow();
      if (engine == null) return await _stop(AutoBackupIssue.noSecrets);
      final report = await engine.run(
        asked: answer == null ? null : _question,
        answer: answer,
        isByHand: isByHand,
      );
      await _take(report);
    } on PlaceError catch (error) {
      await _stop(issueOf(error.problem));
      if (error.problem == PlaceProblem.offline) _tryLater();
    } on SecretsUnavailable {
      final outcome = await SyncEngine.secretsFailed(
        _around,
        isByHand: isByHand,
      );
      if (outcome != SyncOutcome.noSecrets) return _tryLater();
      await _stop(AutoBackupIssue.noSecrets);
    } catch (error) {
      // Its text could hold something personal.
      _logger.severe('A run failed: ${error.runtimeType}');
      await _stop(AutoBackupIssue.failed);
    }
  }

  /// Null if there is no login. A run can have brought another password.
  Future<WorkerEngine?> _engineNow() async {
    final before = _engine;
    if (before != null && _login == _engineLogin) return before;
    final place = await _placeNow();
    _engineLogin = _login;
    return place == null ? null : _engine = WorkerEngine(_worker, place);
  }

  Future<PlaceMaker?> _placeNow() async {
    final login = _login = await secrets.login();
    return login == null ? null : placeOf(login);
  }

  Future<void> _stop(AutoBackupIssue issue) async {
    _issue = issue;
    if (!issue.needsPerson) return;
    final db = await DatabaseHelper().database;
    await SyncStore.write(db, SyncValue.stopped, issue.name);
  }

  /// Somebody used the app all the time, there is no network, or the phone is
  /// still locked.
  void _tryLater() => scheduleMicrotask(() => _soon(between));

  Future<void> _take(SyncReport report) async {
    switch (report.outcome) {
      case SyncOutcome.done:
      case SyncOutcome.waitsToShow:
      case SyncOutcome.asks:
      case SyncOutcome.notShown:
        _report = report;
        _question = report.question;
        _waits = report.outcome == SyncOutcome.waitsToShow;
        _issue = report.outcome == SyncOutcome.notShown
            ? AutoBackupIssue.notShown
            : null;
        final db = await DatabaseHelper().database;
        await SyncStore.write(db, SyncValue.stopped, null);
        await SyncStore.write(
          db,
          SyncValue.savedAt,
          now().millisecondsSinceEpoch,
        );
      case SyncOutcome.locked:
        await _stop(AutoBackupIssue.locked);
      case SyncOutcome.noSecrets:
        await _stop(AutoBackupIssue.noSecrets);
      case SyncOutcome.unfinished:
        _tryLater();
      case SyncOutcome.workout:
      case SyncOutcome.off:
        break;
    }
  }

  @override
  Future<void> saveNow() => _run(isByHand: true);

  @override
  Future<void> answer({required bool deletes}) => _run(
    isByHand: true,
    answer: deletes ? BrakeAnswer.delete : BrakeAnswer.keep,
  );

  @override
  AutoBackupSetup setUp() => StoredAutoBackupSetup(this);

  /// Work of a set-up, with nothing else beside it.
  Future<T> work<T>(SyncWork<T> work) => _queue.run(() => _worker.run(work));

  /// The end of a set-up.
  Future<void> turnedOn() async {
    _issue = null;
    if (await SyncStore.exists(await DatabaseHelper().database)) {
      final db = await DatabaseHelper().database;
      await SyncStore.write(db, SyncValue.stopped, null);
    }
    await load();
    await saveNow();
  }

  @override
  Future<void> turnOff() => _alone(() async {
    await _switch.turnOff(_engine);
    _forgetAll();
    await _read();
  });

  /// Ends what is going on, and lets nothing begin before [action] is over.
  Future<T> rest<T>(Future<T> Function() action) {
    _worker.abandon();
    return _queue.run(action);
  }

  Future<T> _alone<T>(Future<T> Function() action) => rest(() async {
    try {
      return await action();
    } finally {
      // The one before may be closed for good.
      _engine = null;
      _worker = _newWorker();
      _tell();
    }
  });

  @override
  Future<void> forget() => _alone(() async {
    await _switch.forget();
    _forgetAll();
  });

  /// Before all data is deleted: nothing of it may be known afterwards.
  Future<void> forgetAll() => _alone(() async {
    if (_state == AutoBackupState.on) await _switch.turnOff(_engine);
    if (await _switch.remembers) await _switch.forget();
    if (_state == AutoBackupState.replaced) await secrets.forget();
    final copies = SafetyCopies.of(await DatabaseHelper().databasePath);
    for (final name in await copies.list()) {
      await copies.remove(name);
    }
    _forgetAll();
  });

  @override
  Future<GoBackEnd> goBack({bool mayLose = false}) => _alone(() async {
    if (needs.isWorkoutRunning()) return GoBackEnd.running;
    try {
      WorkerEngine? engine;
      try {
        engine = await _engineNow();
      } on SecretsUnavailable {
        // Then nothing can be sent.
      }
      await _switch.undoJoin(engine, mayLose: mayLose);
    } on NotSent {
      return GoBackEnd.notSaved;
    } on NoSafetyCopy {
      return GoBackEnd.noCopy;
    } catch (error) {
      _logger.severe('Could not go back: ${error.runtimeType}');
      return GoBackEnd.failed;
    }
    _forgetAll();
    await needs.reloadAll();
    return GoBackEnd.done;
  });

  @override
  Future<List<SavedDay>> days() => _queue.run(() async {
    final place = await _placeNow() ?? (throw const SecretsUnavailable());
    return [
      for (final day in await _worker.run(SyncJobs.days(place)))
        (
          id: day.file,
          savedAt: day.savedAt,
          phone: day.phone,
          isBeforeJoin: day.isBeforeJoin,
        ),
    ];
  });

  @override
  Future<({BackupResult result, OpenBackup? backup})> openDay(SavedDay day) =>
      _queue.run(() async {
        try {
          final place = await _placeNow() ?? (throw const SecretsUnavailable());
          final EarlierDay chosen = (
            file: day.id,
            savedAt: day.savedAt,
            phone: day.phone,
            isBeforeJoin: day.isBeforeJoin,
          );
          final lock = PhoneBook.lockIn(_values);
          return await needs.openWritten(
            (path) => _worker.run(
              SyncJobs.writeDay(place, chosen, path, book!, lock),
            ),
            savedAt: day.savedAt,
          );
        } catch (error) {
          _logger.warning('No earlier day: ${error.runtimeType}');
          return (result: BackupResult.failed, backup: null);
        }
      });

  @override
  void addQuietPlace(ValueGetter<bool> isQuiet) => _quiet.add(isQuiet);

  @override
  void removeQuietPlace(ValueGetter<bool> isQuiet) => _quiet.remove(isQuiet);

  @override
  void becameQuiet() {
    if (_waits) _soon(_atOnce);
  }

  @override
  void appShown() {
    final last = _lastRun;
    if (last == null || _waits || hasUnsaved || _since(last) >= old) {
      _soon(_atOnce);
    }
  }

  @override
  void appHidden() {
    if (_state != AutoBackupState.on && !remembers) return;
    _timer?.cancel();
    unawaited(_run());
  }

  void _tell() {
    if (!_isDisposed) notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _timer?.cancel();
    if (_isListening) {
      needs.session.removeListener(_sessionChanged);
      needs.data.removeListener(_dataChanged);
    }
    unawaited(_worker.close());
    super.dispose();
  }
}

// policy: allow-public-api also what a set-up says.
AutoBackupIssue issueOf(PlaceProblem problem) => switch (problem) {
  PlaceProblem.offline => AutoBackupIssue.offline,
  PlaceProblem.refused => AutoBackupIssue.refused,
  PlaceProblem.unsupported => AutoBackupIssue.unsupported,
  PlaceProblem.full => AutoBackupIssue.full,
  PlaceProblem.gone => AutoBackupIssue.gone,
  PlaceProblem.notSafe => AutoBackupIssue.notSafe,
  PlaceProblem.strange => AutoBackupIssue.strange,
};

// policy: allow-public-api also what a set-up asks.
MuchDeleted askedOf(BrakeQuestion question) => MuchDeleted(
  isHere: question.side == BrakeSide.here,
  workouts: question.workouts,
  plans: question.plans,
  bodyWeights: question.weights,
  ownExercises: question.exercises,
);
