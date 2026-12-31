import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/sync/cloud_calls.dart';
import 'package:zenith/services/sync/cloud_tokens.dart';
import 'package:zenith/services/sync/place.dart';

/// Gives out one token after the other.
class _Tokens implements AccessTokens {
  final refused = <String?>[];
  @override
  Future<String> token({String? refused}) async {
    this.refused.add(refused);
    return 'token${this.refused.length}';
  }
}

void main() {
  late HttpServer server;
  late _Tokens tokens;
  final answers = <(int, Map<String, String>)>[];
  final seen = <String?>[];
  final waits = <Duration>[];
  setUp(() async {
    HttpOverrides.global = null;
    answers.clear();
    seen.clear();
    waits.clear();
    tokens = _Tokens();
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) async {
      seen.add(request.headers.value('authorization'));
      final (status, headers) = answers.isEmpty
          ? (200, const <String, String>{})
          : answers.removeAt(0);
      request.response.statusCode = status;
      headers.forEach(request.response.headers.set);
      await request.response.close();
    });
  });

  CloudCalls calls({bool Function(int status)? isBusy}) => CloudCalls(
    tokens,
    isBusy: (answer) => isBusy?.call(answer.status) ?? false,
    wait: (pause) async => waits.add(pause),
  );
  Future<int> call(CloudCalls calls, {bool isOnce = false}) async =>
      (await calls.call(
        'GET',
        Uri.parse('http://127.0.0.1:${server.port}/a'),
        isOnce: isOnce,
      )).status;

  Matcher failsWith(PlaceProblem problem) =>
      throwsA(isA<PlaceError>().having((it) => it.problem, 'problem', problem));

  test('a token that ran out is changed once', () async {
    answers.add((401, const {}));
    expect(await call(calls()), 200);
    expect(seen, ['Bearer token1', 'Bearer token2']);
    expect(tokens.refused, [null, 'token1']);

    answers.addAll([(401, const {}), (401, const {})]);
    await expectLater(call(calls()), failsWith(PlaceProblem.refused));
    expect(seen, hasLength(4));
  });

  test('waits as long as the cloud says', () async {
    answers.addAll([
      (429, const {'retry-after': '7'}),
      (503, const {}),
      (500, const {'retry-after': 'soon'}),
    ]);
    expect(await call(calls()), 200);
    expect(waits, const [
      Duration(seconds: 7),
      Duration(seconds: 2),
      Duration(seconds: 4),
    ]);
  });

  test('gives up where that takes too long', () async {
    answers.add((429, const {'retry-after': '3600'}));
    await expectLater(call(calls()), failsWith(PlaceProblem.offline));
    final late = HttpDate.format(DateTime.now().add(const Duration(hours: 1)));
    answers.add((503, {'retry-after': late}));
    await expectLater(call(calls()), failsWith(PlaceProblem.offline));
    expect(waits, isEmpty);
    answers.addAll([for (var i = 0; i < 4; i++) (503, const {})]);
    await expectLater(call(calls()), failsWith(PlaceProblem.offline));
    expect(waits, hasLength(3));
    expect(answers, isEmpty);
  });

  test('what may have been done is not done again', () async {
    answers.add((503, const {}));
    await expectLater(
      call(calls(), isOnce: true),
      failsWith(PlaceProblem.offline),
    );
    expect(seen, hasLength(1));
    // This one was not done for sure.
    answers.add((429, const {}));
    expect(await call(calls(), isOnce: true), 200);
  });

  test('every cloud can say in its own way that it is busy', () async {
    answers.add((403, const {}));
    expect(await call(calls()), 403);
    answers.add((403, const {}));
    expect(await call(calls(isBusy: (status) => status == 403)), 200);
    // No space left is no matter of waiting.
    answers.add((507, const {}));
    expect(await call(calls()), 507);
  });
}
