import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/secret_store.dart';
import 'package:zenith/services/sync/sync_secrets.dart';

class _Memory implements SecretStore {
  final values = <String, String>{};
  @override
  Future<String?> read(String name) async => values[name];
  @override
  Future<void> write(String name, String? value) async =>
      value == null ? values.remove(name) : values[name] = value;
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
    await secrets.keepLogin('sam "x"', 'pass:wörd ');
    expect(await secrets.read(), 'writer');
    expect(await secrets.bookKey('a'), key);
    expect(await secrets.login(), (name: 'sam "x"', password: 'pass:wörd '));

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
