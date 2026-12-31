import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/sync/phone_google.dart';
import 'package:zenith/services/sync/place.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const channel = MethodChannel(PhoneGoogleService.channelName);
  const google = PhoneGoogleService();
  final calls = <Object?>[];
  Object? answer;
  setUp(() {
    calls.clear();
    answer = null;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add([call.method, call.arguments]);
      if (answer case final Exception error) throw error;
      return answer;
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  Matcher failsWith(PlaceProblem problem) =>
      throwsA(isA<PlaceError>().having((it) => it.problem, 'problem', problem));

  test('asks the phone for an account and then only for tokens', () async {
    expect(await google.ask('files'), isNull);
    answer = 'token 1';
    expect(await google.ask('files'), 'token 1');
    calls.clear();

    final tokens = PhoneTokens(google, 'files', 'sam@a.example');
    expect(await tokens.token(), 'token 1');
    expect(await tokens.token(), 'token 1');
    answer = 'token 2';
    expect(await tokens.token(refused: 'token 1'), 'token 2');
    expect(await tokens.token(refused: 'token 1'), 'token 2');
    expect(calls, [
      [
        'token',
        {'scope': 'files', 'account': 'sam@a.example', 'refused': null},
      ],
      [
        'token',
        {'scope': 'files', 'account': 'sam@a.example', 'refused': 'token 1'},
      ],
    ]);
  });

  test('a problem comes without a text of the phone', () async {
    for (final problem in PlaceProblem.values) {
      answer = PlatformException(code: problem.name, message: 'sam@a.example');
      await expectLater(google.ask('files'), failsWith(problem));
    }
    answer = PlatformException(code: 'other');
    await expectLater(
      google.token('files', 'a'),
      failsWith(PlaceProblem.strange),
    );
    answer = null;
    await expectLater(
      google.token('files', 'a'),
      failsWith(PlaceProblem.strange),
    );
    messenger.setMockMethodCallHandler(channel, null);
    await expectLater(
      google.token('files', 'a'),
      failsWith(PlaceProblem.unsupported),
    );
  });
}
