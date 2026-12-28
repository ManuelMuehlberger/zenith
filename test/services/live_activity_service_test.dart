import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/live_activity_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const channel = MethodChannel(LiveActivityService.channelName);
  late List<MethodCall> calls;
  late LiveActivityService service;

  void answer(Future<Object?> Function(MethodCall call) handler) =>
      messenger.setMockMethodCallHandler(channel, (call) {
        calls.add(call);
        return handler(call);
      });

  setUp(() {
    calls = [];
    service = LiveActivityService();
  });
  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    debugDefaultTargetPlatformOverride = null;
  });

  test('hands over the card, its cover and the taps', () async {
    answer((call) async => call.method == 'taps' ? ['{}'] : null);

    await service.show('card');
    await service.show(null);
    await service.keepCover('a', Uint8List(2));

    expect(await service.taps(), ['{}']);
    expect(calls.map((call) => call.method), [
      'show',
      'show',
      'keepCover',
      'taps',
    ]);
    expect([calls[0].arguments, calls[1].arguments], ['card', null]);
    expect(calls[2].arguments, {'key': 'a', 'png': Uint8List(2)});
  });

  test('tells what the phone tells', () async {
    answer((call) async => 'finish');
    var tapped = 0;
    final opened = <String>[];
    Future<void> tell(String method, [Object? arguments]) =>
        messenger.handlePlatformMessage(
          channel.name,
          channel.codec.encodeMethodCall(MethodCall(method, arguments)),
          null,
        );

    service.listen(onTapped: () => tapped++, onOpened: opened.add);
    await pumpEventQueue();
    // This one started the app.
    expect(opened, ['finish']);

    await tell('tapped');
    await tell('opened', 'workout');

    expect(tapped, 1);
    expect(opened, ['finish', 'workout']);
  });

  test('asks for the permission once, on iPhone only for a rest', () async {
    answer((call) async => false);
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await service.askPermission(resting: false);
    expect(calls, isEmpty);

    await service.askPermission(resting: true);
    await service.askPermission(resting: true);
    expect(calls.single.method, 'askPermission');

    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await LiveActivityService().askPermission(resting: false);
    expect(calls, hasLength(2));
  });

  test('vibrates itself only on iPhone', () async {
    final platform = <String>[];
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      platform.add(call.method);
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );

    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await service.vibrate();
    expect(platform, isEmpty);
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await service.vibrate();
    expect(platform, ['HapticFeedback.vibrate']);
  });

  test('plays the sound of a rest itself only on iPhone', () async {
    answer((call) async => null);
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await service.playRestEnd();
    expect(calls, isEmpty);
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await service.playRestEnd();
    expect(calls.single.method, 'playRestEnd');
  });

  test('without a live card nothing happens', () async {
    service.listen(onTapped: () {}, onOpened: (_) => fail('nobody told'));

    await service.show('card');

    expect(await service.taps(), isEmpty);
  });

  test('there is one instance', () {
    expect(LiveActivityService.instance, same(LiveActivityService.instance));
  });
}
