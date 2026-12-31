import 'dart:typed_data';

import '../../domain/auto_backup.dart';
import 'book_lock.dart';
import 'brake.dart';
import 'cloud_app.dart';
import 'cloud_tokens.dart';
import 'crypt.dart';
import 'earlier_days.dart';
import 'google_drive_place.dart';
import 'new_id.dart';
import 'one_drive_place.dart';
import 'phone_folder_place.dart';
import 'phone_folders.dart';
import 'phone_google.dart';
import 'recovery_key.dart';
import 'sync_engine.dart';
import 'sync_secrets.dart';
import 'sync_setup.dart';
import 'sync_worker.dart';
import 'unlock.dart';
import 'webdav_address.dart';
import 'webdav_place.dart';
import 'worker_engine.dart';

/// The key of a book and its lock, or null for a book without a password.
// policy: allow-public-api what a person can open.
typedef OpenedBook = ({Uint8List key, BookLock lock});

/// What the page does in a worker. Each of these returns a function that is sent
/// there, so it holds its own parameters and nothing else.
// policy: allow-public-api the steps of setting up.
abstract final class SyncJobs {
  /// The place that a [login] leads to. Null if its address cannot be used.
  static PlaceMaker? placeOf(
    SyncLogin login, {
    CloudApps apps = const CloudApps(),
  }) => switch (login.place) {
    BackupPlace.server =>
      WebDavAddress.parse(login.address).address == null
          ? null
          : _webDav(login.address, login.name, login.password),
    BackupPlace.folder => _folder(login),
    BackupPlace.googleDrive => _googleDrive(login, apps.google),
    BackupPlace.oneDrive => _oneDrive(login, apps.microsoft),
  };

  static PlaceMaker _webDav(String address, String name, String password) =>
      (_) => WebDavPlace(
        WebDavAddress.parse(address).address!,
        name: name,
        password: password,
      );

  static PlaceMaker _folder(SyncLogin login) =>
      (tools) => _openFolder(login, tools);

  static PhoneFolderPlace _openFolder(SyncLogin login, WorkerTools tools) =>
      PhoneFolderPlace(
        tools.folders,
        login.password,
        mark: PhoneFolderPlace.markIn(login.address),
        onRenewed: _keeperOf(login, tools),
      );

  static PlaceMaker _googleDrive(SyncLogin login, CloudApp app) =>
      (tools) => GoogleDrivePlace(
        app,
        login.password.isEmpty
            ? PhoneTokens(tools.google, app.scopes.first, login.name)
            : _tokensOf(login, app, tools),
        folder: login.address,
      );

  static PlaceMaker _oneDrive(SyncLogin login, CloudApp app) =>
      (tools) => OneDrivePlace(
        app,
        _tokensOf(login, app, tools),
        folder: login.address,
      );

  static AccessTokens _tokensOf(
    SyncLogin login,
    CloudApp app,
    WorkerTools tools,
  ) => RefreshedTokens(
    TokenServer(app),
    login.password,
    onRenewed: _keeperOf(login, tools),
  );

  /// Keeps each password that comes instead of the one in [login], one after the
  /// other.
  static Future<void> Function(String password) _keeperOf(
    SyncLogin login,
    WorkerTools tools,
  ) {
    var kept = login;
    return (password) async {
      final before = kept;
      kept = _renewed(login, password);
      await tools.secrets.renew(before, password);
    };
  }

  static SyncLogin _renewed(SyncLogin login, String password) => (
    place: login.place,
    address: login.address,
    name: login.name,
    password: password,
  );

  /// Finds the folder in the account of a person who just signed in, or makes
  /// one. [before] is the folder that this phone knows. Returns how it is reached
  /// from then on.
  static SyncWork<SyncLogin> findGoogleDrive(
    CloudApp app,
    GivenTokens given, {
    required String before,
  }) => (tools) async {
    final drive = GoogleDrivePlace(app, FirstToken(given.access));
    final account = await drive.account();
    return (
      place: BackupPlace.googleDrive,
      address: await drive.findFolder(before: before),
      name: account,
      password: given.refresh ?? '',
    );
  };

  /// The same for OneDrive, where each account has one folder for the app.
  static SyncWork<SyncLogin> findOneDrive(CloudApp app, GivenTokens given) =>
      (tools) async {
        final (:id, :owner) = await OneDrivePlace(
          app,
          FirstToken(given.access),
        ).root();
        return (
          place: BackupPlace.oneDrive,
          address: id,
          name: owner,
          password: given.refresh!,
        );
      };

  /// Gives a folder that was just picked its mark, and returns how it is
  /// reached from then on.
  static SyncWork<SyncLogin> markFolder(PickedFolder picked) => (tools) async {
    final SyncLogin login = (
      place: BackupPlace.folder,
      address: '',
      name: picked.name,
      password: picked.bookmark,
    );
    final address = await _openFolder(login, tools).leaveMark();
    return (
      place: login.place,
      address: address,
      name: login.name,
      password: login.password,
    );
  };

  static SyncWork<List<FoundBook>> look(PlaceMaker place) =>
      (tools) => SyncSetup(place(tools), tools.around).look();

  /// [typed] is the password or the recovery key.
  static SyncWork<({OpenedBook? opened, UnlockProblem? problem})> unlock(
    PlaceMaker place,
    String book,
    String typed,
  ) => (tools) async {
    final crypt = Crypt();
    final recovery = RecoveryKey.parse(typed);
    final (:key, :lock, :problem) = await unlockBook(
      place(tools),
      book: book,
      crypt: crypt,
      open: (lock) async =>
          (recovery == null
              ? null
              : lock.openWithRecovery(crypt, book, recovery)) ??
          await lock.openWithPassword(crypt, book, typed),
    );
    return (
      opened: key == null ? null : (key: key, lock: lock!),
      problem: problem,
    );
  };

  /// Opens a book with the [key] that the phone kept.
  static SyncWork<OpenedBook?> openWith(
    PlaceMaker place,
    String book,
    Uint8List key,
  ) => (tools) async {
    final found = await unlockBook(
      place(tools),
      book: book,
      crypt: Crypt(),
      open: (_) async => key,
    );
    return found.key == null ? null : (key: key, lock: found.lock!);
  };

  /// Makes a new book with a [password], and a recovery key to write down.
  static SyncWork<({String book, OpenedBook opened, String recovery})> protect(
    String password, {
    Hardness hardness = const Hardness(),
  }) => (tools) async {
    final crypt = Crypt();
    final book = newSyncId();
    final key = crypt.random(Crypt.keyBytes);
    final recovery = RecoveryKey.random(crypt);
    final lock = await BookLock.make(
      crypt,
      book: book,
      key: key,
      password: password,
      recovery: recovery,
      now: tools.around.now(),
      hardness: hardness,
    );
    return (
      book: book,
      opened: (key: key, lock: lock),
      recovery: recovery.text,
    );
  };

  static SyncWork<void> begin(String book, BookLock? lock) =>
      (tools) => SyncEngine.begin(tools.around, book: book, lock: lock);

  static SyncWork<JoinOffer> offer(
    PlaceMaker place,
    String book,
    OpenedBook? opened,
  ) =>
      (tools) => SyncSetup(
        place(tools),
        tools.around,
      ).offer(book, seal: _sealOf(opened));

  static SyncWork<JoinResult> join(
    PlaceMaker place,
    JoinOffer offer,
    JoinWay way,
    BrakeQuestion? asked,
    BrakeAnswer? answer,
  ) =>
      (tools) => SyncSetup(
        place(tools),
        tools.around,
      ).join(offer, way: way, asked: asked, answer: answer);

  static SyncWork<void> goOn(
    PlaceMaker place,
    String book,
    OpenedBook? opened,
  ) =>
      (tools) => SyncSetup(
        place(tools),
        tools.around,
      ).goOn(book, seal: _sealOf(opened));

  static BookSeal? _sealOf(OpenedBook? opened) =>
      opened == null ? null : BookSeal(Crypt(), opened.key, opened.lock);

  /// Notes what was changed. Nothing is sent.
  static Future<void> note(WorkerTools tools) => SyncEngine.note(tools.around);

  static SyncWork<List<EarlierDay>> days(PlaceMaker place) =>
      (tools) => EarlierDays(place(tools), tools.around).list();

  /// Makes the copy of the data at [path] one of [day].
  static SyncWork<void> writeDay(
    PlaceMaker place,
    EarlierDay day,
    String path,
    String book,
    BookLock? lock,
  ) => (tools) async {
    final seal = lock == null ? null : await tools.around.seal(book, lock);
    await EarlierDays(place(tools), tools.around).write(day, path, seal: seal);
  };
}
