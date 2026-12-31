import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/secret_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const channel = MethodChannel(SecretStoreService.channelName);
  const store = SecretStoreService();
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('hands names and values to the phone', () async {
    final calls = <Object>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add([call.method, call.arguments]);
      return call.method == 'read' ? 'value' : null;
    });
    expect(await store.read('a'), 'value');
    await store.write('a', 'b');
    await store.write('a', null);
    await store.clear();
    expect(calls, [
      [
        'read',
        {'name': 'a'},
      ],
      [
        'write',
        {'name': 'a', 'value': 'b'},
      ],
      [
        'write',
        {'name': 'a', 'value': null},
      ],
      ['clear', null],
    ]);
  });

  test('an error says nothing of what was kept', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      throw PlatformException(code: 'x', message: 'secret', details: 'secret');
    });
    for (final call in [
      store.read('a'),
      store.write('a', 'secret'),
      store.clear(),
    ]) {
      await expectLater(
        call,
        throwsA(
          isA<SecretsUnavailable>().having(
            (it) => '$it',
            'text',
            isNot(contains('secret')),
          ),
        ),
      );
    }
  });

  test('without a phone behind it nothing can be kept', () async {
    await expectLater(store.read('a'), throwsA(isA<SecretsUnavailable>()));
  });
}
