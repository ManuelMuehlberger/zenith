import 'package:logging/logging.dart';

import '../domain/auto_backup.dart';
import '../domain/stores.dart';
import '../services/secret_store.dart';
import '../services/sync/brake.dart';
import '../services/sync/differences.dart';
import '../services/sync/new_id.dart';
import '../services/sync/place.dart';
import '../services/sync/safety_copies.dart';
import '../services/sync/sync_jobs.dart';
import '../services/sync/sync_secrets.dart';
import '../services/sync/sync_setup.dart';
import '../services/sync/unlock.dart';
import '../services/sync/webdav_address.dart';
import '../services/sync/worker_engine.dart';
import 'auto_backup.dart';

/// Holds what a person typed until it is used.
// policy: allow-public-api the AutoBackupSetup of the real app.
class StoredAutoBackupSetup implements AutoBackupSetup {
  StoredAutoBackupSetup(this._backup);

  final StoredAutoBackup _backup;
  final _logger = Logger('AutoBackupSetup');

  SyncLogin? _typed;
  late PlaceMaker _place;
  AutoBackupIssue? _issue;

  /// The book that was made, opened or chosen.
  String? _book;
  OpenedBook? _opened;
  JoinOffer? _offer;
  BrakeQuestion? _question;

  @override
  ({String address, String name})? get before => switch (_backup.login) {
    (place: BackupPlace.server, :final address, :final name, password: _) => (
      address: address,
      name: name,
    ),
    _ => null,
  };

  @override
  List<BackupPlace> get places => [
    if (_backup.folders != null) BackupPlace.folder,
    ..._backup.clouds.places,
    BackupPlace.server,
  ];

  @override
  AutoBackupIssue? get issue => _issue;

  @override
  MuchDeleted? get question => _question == null ? null : askedOf(_question!);

  @override
  JoinPreview? get changed => _offer == null ? null : _previewOf(_offer!);

  @override
  Future<ServerAnswer> connect({
    required String address,
    required String name,
    required String password,
    bool isNearFine = false,
  }) async {
    switch (WebDavAddress.parse(address)) {
      case (address: _, problem: AddressProblem.unreadable):
        return const AddressUnreadable();
      case (address: _, problem: AddressProblem.notSafe):
        return const AddressNotSafe();
      case (address: final parsed?, problem: _)
          when parsed.isOpen && !isNearFine:
        return const AddressIsOpen();
      default:
        return _lookAt((
          place: BackupPlace.server,
          address: address.trim(),
          name: name.trim(),
          password: password,
        ));
    }
  }

  @override
  Future<ServerAnswer?> choose(BackupPlace place) async {
    try {
      final login = await _choose(place);
      return login == null ? null : await _lookAt(login);
    } catch (error) {
      return _failedOf(error);
    }
  }

  Future<SyncLogin?> _choose(BackupPlace place) async {
    switch (place) {
      case BackupPlace.server:
        throw ArgumentError('it is typed');
      case BackupPlace.folder:
        final picked = await _backup.folders!.pick();
        return picked == null
            ? null
            : _backup.work(SyncJobs.markFolder(picked));
      case BackupPlace.googleDrive:
        final given = await _backup.clouds.to(place);
        return given == null
            ? null
            : _backup.work(
                SyncJobs.findGoogleDrive(
                  _backup.clouds.apps.google,
                  given,
                  before: _addressIn(place),
                ),
              );
      case BackupPlace.oneDrive:
        final given = await _backup.clouds.to(place);
        return given == null
            ? null
            : _backup.work(
                SyncJobs.findOneDrive(_backup.clouds.apps.microsoft, given),
              );
    }
  }

  /// Where it saves now, if that is in the same kind of [place].
  String _addressIn(BackupPlace place) => switch (_backup.login) {
    final login? when login.place == place => login.address,
    _ => '',
  };

  @override
  Future<ServerAnswer> connectAgain() async {
    final login = _backup.login;
    return login == null
        ? const ServerFailed(AutoBackupIssue.noSecrets)
        : _lookAt(login);
  }

  Future<ServerAnswer> _lookAt(SyncLogin login) async {
    final place = _backup.placeOf(login);
    if (place == null) return const AddressUnreadable();
    try {
      final books = await _backup.work(SyncJobs.look(place));
      _typed = login;
      _place = place;
      return ServerReached([for (final book in books) await _dataOf(book)]);
    } catch (error) {
      return _failedOf(error);
    }
  }

  ServerFailed _failedOf(Object error) {
    if (error is PlaceError) return ServerFailed(issueOf(error.problem));
    _logger.severe('Could not look: ${error.runtimeType}');
    return const ServerFailed(AutoBackupIssue.failed);
  }

  Future<FoundData> _dataOf(FoundBook found) async => (
    id: found.book,
    phones: found.phones,
    savedAt: found.savedAt,
    needsPassword:
        (found.isLocked ?? false) &&
        (_backup.remembers || await _keyOf(found.book) == null),
    isKnown: _backup.book == found.book,
  );

  /// Kept from before a backup was restored.
  Future<OpenedBook?> _keyOf(String book) async {
    try {
      final key = await _backup.secrets.bookKey(book);
      if (key == null) return null;
      final opened = await _backup.work(SyncJobs.openWith(_place, book, key));
      if (opened != null) {
        _book = book;
        _opened = opened;
      }
      return opened;
    } on SecretsUnavailable {
      return null;
    }
  }

  @override
  Future<UnlockEnd> unlock(FoundData data, String typed) async {
    try {
      final (:opened, :problem) = await _backup.work(
        SyncJobs.unlock(_place, data.id, typed),
      );
      if (opened != null) {
        _book = data.id;
        _opened = opened;
      }
      return switch (problem) {
        null => UnlockEnd.open,
        UnlockProblem.wrong => UnlockEnd.wrong,
        UnlockProblem.nothing || UnlockProblem.damaged => UnlockEnd.damaged,
        UnlockProblem.tooNew => UnlockEnd.tooNew,
        UnlockProblem.memory => UnlockEnd.failed,
      };
    } on PlaceError catch (error) {
      _issue = issueOf(error.problem);
      return UnlockEnd.server;
    } catch (error) {
      _logger.severe('Could not unlock: ${error.runtimeType}');
      return UnlockEnd.failed;
    }
  }

  @override
  Future<String> protect(String password) async {
    final made = await _backup.work(
      SyncJobs.protect(password, hardness: _backup.hardness),
    );
    _book = made.book;
    _opened = made.opened;
    return made.recovery;
  }

  @override
  Future<JoinEnd> begin() => _end(() async {
    final book = _book ??= newSyncId();
    await _keepSecrets(book);
    await _backup.work(SyncJobs.begin(book, _opened?.lock));
    return JoinEnd.done;
  });

  Future<void> _keepSecrets(String book) =>
      _backup.secrets.keepAgain(book: book, login: _typed!, key: _opened?.key);

  OpenedBook? _openedOf(FoundData data) => data.id == _book ? _opened : null;

  @override
  Future<({JoinPreview? preview, JoinEnd end})> preview(FoundData data) async {
    _offer = null;
    try {
      final offer = await _backup.work(
        SyncJobs.offer(_place, data.id, _openedOf(data)),
      );
      _offer = offer;
      return (preview: _previewOf(offer), end: JoinEnd.done);
    } catch (error) {
      return (preview: null, end: _endOf(error));
    }
  }

  static JoinPreview _previewOf(JoinOffer offer) => JoinPreview(
    contents: offer.contents,
    differs: _differencesOf(offer.differs),
    phones: [for (final phone in offer.phones) phone.name],
    damaged: offer.damaged,
    hasPassword: offer.isLocked,
  );

  static DataDifferences _differencesOf(Differences found) => DataDifferences(
    workouts: found.workouts,
    bodyWeights: found.bodyWeights,
    plans: found.plans,
    exercises: found.exercises,
    folders: found.folders,
    hasOtherSettings: found.hasOtherSettings,
  );

  @override
  Future<JoinEnd> join({bool phoneCounts = false, bool? deletes}) =>
      _end(() async {
        final offer = _offer!;
        _book = offer.book;
        await _keepSecrets(offer.book);
        final result = await _backup.work(
          SyncJobs.join(
            _place,
            offer,
            phoneCounts ? JoinWay.phoneCounts : JoinWay.together,
            deletes == null ? null : _question,
            switch (deletes) {
              null => null,
              true => BrakeAnswer.delete,
              false => BrakeAnswer.keep,
            },
          ),
        );
        _question = result.question;
        if (result.offer case final changed?) _offer = changed;
        return switch (result.outcome) {
          JoinOutcome.done => JoinEnd.done,
          JoinOutcome.asks => JoinEnd.asks,
          JoinOutcome.changed => JoinEnd.changed,
          JoinOutcome.workout => JoinEnd.running,
        };
      });

  @override
  Future<JoinEnd> goOn(FoundData data) => _end(() async {
    await _keepSecrets(data.id);
    await _backup.work(SyncJobs.goOn(_place, data.id, _openedOf(data)));
    return JoinEnd.done;
  });

  @override
  Future<JoinEnd> keep() => _end(() async {
    final book = _backup.book!;
    if (_book != book) _opened = null;
    await _keepSecrets(book);
    return JoinEnd.done;
  });

  /// Does the last step. If nothing came of it, the phone does not keep how to
  /// reach the server.
  Future<JoinEnd> _end(Future<JoinEnd> Function() last) async {
    if (_backup.needs.isWorkoutRunning()) return JoinEnd.running;
    JoinEnd end;
    try {
      end = await last();
    } catch (error) {
      end = _endOf(error);
    }
    if (end == JoinEnd.done) {
      await _backup.turnedOn();
    } else if (_backup.state == AutoBackupState.off) {
      await _forgetSecrets();
    }
    return end;
  }

  Future<void> _forgetSecrets() async {
    try {
      await _backup.secrets.forget();
    } on SecretsUnavailable {
      // The next time writes over them.
    }
  }

  JoinEnd _endOf(Object error) {
    if (error is PlaceError) {
      _issue = issueOf(error.problem);
      return JoinEnd.server;
    }
    if (error is CannotJoin) {
      return switch (error.problem) {
        JoinProblem.nothing || JoinProblem.damaged => JoinEnd.damaged,
        JoinProblem.tooNew => JoinEnd.tooNew,
      };
    }
    if (error is NoSafetyCopy) return JoinEnd.noCopy;
    _logger.severe('Could not set up: ${error.runtimeType}');
    return JoinEnd.failed;
  }
}
