import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/health_bridge.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const channel = MethodChannel(HealthBridgeService.channelName);
  const bridge = HealthBridgeService();
  late List<MethodCall> calls;

  void answer(Object? Function(MethodCall call) handler) =>
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return handler(call);
      });

  setUp(() => calls = []);
  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    debugDefaultTargetPlatformOverride = null;
  });

  test('is called what the phone calls it', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    expect(bridge.name, 'Apple Health');
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(bridge.name, 'Health Connect');
  });

  test('is not there without a phone behind it, or when that fails', () async {
    expect(await bridge.isAvailable(), isFalse);
    answer((_) => throw PlatformException(code: 'health'));
    expect(await bridge.isAvailable(), isFalse);
    answer((_) => true);
    expect(await bridge.isAvailable(), isTrue);
  });

  test('tells what is allowed, as far as the phone does', () async {
    answer((_) => {'read': null, 'write': true});
    expect(await bridge.ask(), (read: null, write: true));
    answer((_) => {'read': false, 'write': false});
    expect(await bridge.access(), (read: false, write: false));
    expect([for (final call in calls) call.method], ['ask', 'access']);
  });

  test('reads what is new since a token', () async {
    answer(
      (_) => {
        'weights': [
          {'id': 'A', 'kg': 78, 'time': 1000, 'ownId': null},
          {'id': 'B', 'kg': 78.5, 'time': 2000, 'ownId': 'mine'},
        ],
        'gone': ['C'],
        'token': 'next',
        'isAll': false,
      },
    );

    final changes = await bridge.changes('last');

    expect(calls.single.arguments, 'last');
    expect(changes.weights, [
      (
        id: 'A',
        kg: 78.0,
        time: DateTime.fromMillisecondsSinceEpoch(1000),
        ownId: null,
      ),
      (
        id: 'B',
        kg: 78.5,
        time: DateTime.fromMillisecondsSinceEpoch(2000),
        ownId: 'mine',
      ),
    ]);
    expect(changes.gone, ['C']);
    expect(changes.token, 'next');
    expect(changes.isAll, isFalse);
  });

  test('writes weights and opens the permissions', () async {
    answer((call) => call.method == 'openSettings' ? true : null);

    await bridge.write([
      (
        id: '',
        ownId: 'mine',
        kg: 78.4,
        time: DateTime.fromMillisecondsSinceEpoch(5000),
      ),
    ]);

    expect(calls.single.arguments, [
      {'ownId': 'mine', 'kg': 78.4, 'time': 5000},
    ]);
    expect(await bridge.openSettings(), isTrue);
  });
}
