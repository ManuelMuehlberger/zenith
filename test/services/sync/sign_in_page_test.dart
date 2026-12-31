import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/sync/place.dart';
import 'package:zenith/services/sync/sign_in_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const channel = MethodChannel(SignInPageService.channelName);
  const service = SignInPageService();
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  Future<Uri?> open() =>
      service.open(Uri.parse('https://a.example/auth?b=c'), scheme: 'app');

  test('hands the page to the phone and the answer back', () async {
    Object? sent;
    String? answer = 'app:/back?code=1&state=2';
    messenger.setMockMethodCallHandler(channel, (call) async {
      sent = [call.method, call.arguments];
      return answer;
    });
    expect((await open())!.queryParameters, {'code': '1', 'state': '2'});
    expect(sent, [
      'open',
      {'page': 'https://a.example/auth?b=c', 'scheme': 'app'},
    ]);
    answer = null;
    expect(await open(), isNull);
  });

  test('no error holds a text of the phone', () async {
    messenger.setMockMethodCallHandler(
      channel,
      (_) async => throw PlatformException(code: 'unsupported', message: 'a'),
    );
    await expectLater(
      open(),
      throwsA(
        isA<PlaceError>().having((it) => '$it', '', 'PlaceError: unsupported'),
      ),
    );
    messenger.setMockMethodCallHandler(
      channel,
      (_) async => throw PlatformException(code: 'a', message: 'code=1'),
    );
    await expectLater(
      open(),
      throwsA(
        isA<PlaceError>().having((it) => '$it', '', 'PlaceError: strange'),
      ),
    );
    messenger.setMockMethodCallHandler(channel, null);
    await expectLater(
      open(),
      throwsA(
        isA<PlaceError>().having(
          (it) => it.problem,
          '',
          PlaceProblem.unsupported,
        ),
      ),
    );
  });
}
