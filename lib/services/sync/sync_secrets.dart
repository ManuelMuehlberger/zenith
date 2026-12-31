import 'dart:convert';
import 'dart:typed_data';

import '../../domain/auto_backup.dart';
import '../secret_store.dart';
import 'sync_engine.dart';

/// How a place is reached. What the texts are depends on the place:
///
/// | | address | name | password |
/// |---|---|---|---|
/// | server | as typed | as typed | as typed |
/// | folder | its mark, see `PhoneFolderPlace` | its name | its bookmark |
/// | Google Drive | the id of its folder | the account | the refresh token, empty where the phone keeps it |
/// | OneDrive | the id of its folder | the name of the person, if known | the refresh token |
// policy: allow-public-api what a person typed or chose to reach a place.
typedef SyncLogin = ({
  BackupPlace place,
  String address,
  String name,
  String password,
});

/// What the sync keeps outside of the database, where only the phone itself can
/// read it.
// policy: allow-public-api the only reader and writer of these secrets.
final class SyncSecrets implements SyncIdentity {
  const SyncSecrets(this._store);

  final SecretStore _store;

  static const _writer = 'writer';
  static const _bookKey = 'bookKey';
  static const _login = 'login';

  @override
  Future<String?> read() => _store.read(_writer);

  @override
  Future<void> keep(String writer) => _store.write(_writer, writer);

  /// Null if there is none, or that of another book.
  Future<Uint8List?> bookKey(String book) async {
    final words = (await _store.read(_bookKey))?.split(' ');
    return words != null && words.length == 2 && words.first == book
        ? base64Decode(words.last)
        : null;
  }

  Future<void> keepBookKey(String book, Uint8List key) =>
      _store.write(_bookKey, '$book ${base64Encode(key)}');

  /// Where the place is, and the name and password for it. The address is here
  /// too, as a restored backup leaves nothing of the sync in the database.
  Future<SyncLogin?> login() async => switch (await _store.read(_login)) {
    null => null,
    final text => switch (jsonDecode(text)) {
      [
        final String place,
        final String address,
        final String name,
        final String password,
      ] =>
        switch (BackupPlace.values.asNameMap()[place]) {
          null => null,
          final place => (
            place: place,
            address: address,
            name: name,
            password: password,
          ),
        },
      // Kept before there were other places than a server.
      [final String address, final String name, final String password] => (
        place: BackupPlace.server,
        address: address,
        name: name,
        password: password,
      ),
      _ => null,
    },
  };

  Future<void> keepLogin(SyncLogin login) => _store.write(
    _login,
    jsonEncode([login.place.name, login.address, login.name, login.password]),
  );

  /// The phone or a server gave another [password] for the same [login]. One
  /// that is not kept, or not any more, stays like that.
  Future<void> renew(SyncLogin login, String password) async {
    if (await this.login() != login) return;
    await keepLogin((
      place: login.place,
      address: login.address,
      name: login.name,
      password: password,
    ));
  }

  /// Keeps what a person typed again. A phone that can no longer open what it
  /// kept begins anew, and then takes another id with the next run.
  // policy: allow-public-api repairs a phone that gives out no secrets.
  Future<void> keepAgain({
    required String book,
    required SyncLogin login,
    Uint8List? key,
  }) async {
    Future<void> keep() async {
      // Reading shows as well whether the phone is broken.
      await read();
      await keepLogin(login);
      if (key != null) await keepBookKey(book, key);
    }

    try {
      await keep();
    } on SecretsUnavailable {
      await _store.clear();
      await keep();
    }
  }

  // policy: allow-public-api when the sync is turned off.
  Future<void> forget() => _store.clear();
}
