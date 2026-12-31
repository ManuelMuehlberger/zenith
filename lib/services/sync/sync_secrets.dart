import 'dart:convert';
import 'dart:typed_data';

import '../secret_store.dart';
import 'sync_engine.dart';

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

  /// The name and password for the place.
  Future<({String name, String password})?> login() async =>
      switch (await _store.read(_login)) {
        null => null,
        final text => switch (jsonDecode(text)) {
          [final String name, final String password] => (
            name: name,
            password: password,
          ),
          _ => null,
        },
      };

  Future<void> keepLogin(String name, String password) =>
      _store.write(_login, jsonEncode([name, password]));

  // policy: allow-public-api when the sync is turned off.
  Future<void> forget() async {
    for (final name in const [_writer, _bookKey, _login]) {
      await _store.write(name, null);
    }
  }
}
