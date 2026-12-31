import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/secret_store.dart';
import 'package:zenith/services/sync/sync_secrets.dart';

class _Memory implements SecretStore {
  final values = <String, String>{};

  /// Whether the phone can no longer open what it kept, until it begins anew.
  bool isBroken = false;

  void _open() => isBroken ? throw const SecretsUnavailable() : null;

  @override
  Future<String?> read(String name) async {
    _open();
    return values[name];
  }

  @override
  Future<void> write(String name, String? value) async {
    _open();
    value == null ? values.remove(name) : values[name] = value;
  }

  @override
  Future<void> clear() async {
    values.clear();
    isBroken = false;
  }
}

void main() {
  test('keeps and forgets all that is secret', () async {
    final store = _Memory();
    final secrets = SyncSecrets(store);
    expect(await secrets.read(), isNull);
    expect(await secrets.bookKey('a'), isNull);
    expect(await secrets.login(), isNull);

    final key = Uint8List.fromList(List.generate(32, (i) => i));
    await secrets.keep('writer');
    await secrets.keepBookKey('a', key);
    const login = (
      address: 'https://a.example/files/',
      name: 'sam "x"',
      password: 'pass:wörd ',
    );
    await secrets.keepLogin(login);
    expect(await secrets.read(), 'writer');
    expect(await secrets.bookKey('a'), key);
    expect(await secrets.login(), login);

    await secrets.forget();
    expect(store.values, isEmpty);
  });

  test('what is typed again repairs a phone that lost its keys', () async {
    final store = _Memory();
    final secrets = SyncSecrets(store);
    final key = Uint8List(32);
    const login = (address: 'a.example', name: 'sam', password: 'new');
    Future<void> typed() =>
        secrets.keepAgain(book: 'a', login: login, key: key);
    await secrets.keep('writer');
    await typed();
    expect(await secrets.read(), 'writer', reason: 'nothing was broken');

    store.isBroken = true;
    await expectLater(secrets.login(), throwsA(isA<SecretsUnavailable>()));
    await typed();
    expect(await secrets.login(), login);
    expect(await secrets.bookKey('a'), key);
    expect(await secrets.read(), isNull, reason: 'the next run takes a new id');

    store.isBroken = true;
    await secrets.forget();
    expect(store.values, isEmpty);
  });

  test('the key of another book is none', () async {
    final secrets = SyncSecrets(_Memory());
    await secrets.keepBookKey('a', Uint8List(32));
    expect(await secrets.bookKey('b'), isNull);
    await secrets.keepBookKey('b', Uint8List(32));
    expect(await secrets.bookKey('a'), isNull);
  });
}
