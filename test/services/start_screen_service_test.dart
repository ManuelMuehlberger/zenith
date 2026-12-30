import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/appearance.dart';
import 'package:zenith/services/start_screen_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const channel = MethodChannel(StartScreenService.channelName);
  const service = StartScreenService();
  late List<Object?> shown;

  setUp(() {
    shown = [];
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'show');
      shown.add(call.arguments);
      return null;
    });
  });
  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    debugDefaultTargetPlatformOverride = null;
  });

  test('tells an Android phone the look by its name', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    for (final appearance in Appearance.values) {
      await service.show(appearance);
    }

    expect(shown, ['automatic', 'light', 'dark']);
  });

  test('an iPhone cannot be told', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await service.show(Appearance.dark);

    expect(shown, isEmpty);
  });

  test('a phone that refuses does not disturb the app', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    messenger.setMockMethodCallHandler(
      channel,
      (_) => throw PlatformException(code: 'mode'),
    );
    await service.show(Appearance.dark);
    messenger.setMockMethodCallHandler(channel, null);
    await service.show(Appearance.dark);

    expect(shown, isEmpty);
  });
}
