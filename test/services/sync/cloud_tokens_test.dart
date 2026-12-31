import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/sync/cloud_app.dart';
import 'package:zenith/services/sync/cloud_tokens.dart';
import 'package:zenith/services/sync/place.dart';

import 'cloud_server.dart';
import 'google_server.dart';

void main() {
  late GoogleServer server;
  late TokenServer tokens;
  setUp(() async {
    server = GoogleServer();
    await server.start();
    addTearDown(server.stop);
    tokens = TokenServer(server.app);
  });

  Matcher failsWith(PlaceProblem problem) =>
      throwsA(isA<PlaceError>().having((it) => it.problem, 'problem', problem));

  void answer(int status, Object json) => server.instead = (request) async {
    CloudServer.say(request.response, status, json);
    await request.response.close();
    return true;
  };

  test('a code and a refresh token give tokens, without a secret', () async {
    final given = await tokens.change(
      code: 'code-1',
      verifier: 'v' * 43,
      redirect: 'app:/back',
    );
    expect(given.access, server.access);
    expect(given.refresh, server.refresh);
    final again = await tokens.refresh(given.refresh!);
    expect(again.access, isNot(given.access));
    expect(again.refresh, isNull);
    expect(server.asked.first.keys, {
      'client_id',
      'grant_type',
      'code',
      'code_verifier',
      'redirect_uri',
    });
    // Nothing of it is in an address, where servers write it down.
    expect(server.requests, ['POST /token', 'POST /token']);
  });

  test('says why there is none', () async {
    for (final (status, error, problem) in [
      (400, 'invalid_grant', PlaceProblem.refused),
      (400, 'interaction_required', PlaceProblem.refused),
      (401, 'invalid_client', PlaceProblem.unsupported),
      (400, 'unauthorized_client', PlaceProblem.unsupported),
      (400, 'invalid_request', PlaceProblem.strange),
      (400, 'temporarily_unavailable', PlaceProblem.offline),
      (429, 'slow', PlaceProblem.offline),
      (503, 'down', PlaceProblem.offline),
    ]) {
      answer(status, {'error': error, 'error_description': 'sam@a.example'});
      await expectLater(tokens.refresh('refresh-1'), failsWith(problem));
    }
    answer(200, {'access_token': 7});
    await expectLater(
      tokens.refresh('refresh-1'),
      failsWith(PlaceProblem.strange),
    );
    server.instead = (request) async {
      request.response.write('<html>Free network, sign in here</html>');
      await request.response.close();
      return true;
    };
    await expectLater(
      tokens.refresh('refresh-1'),
      failsWith(PlaceProblem.strange),
    );
    await server.stop();
    await expectLater(
      tokens.refresh('refresh-1'),
      failsWith(PlaceProblem.offline),
    );
  });

  test('the right to the files has to be among what is allowed', () async {
    server.scope = 'https://www.googleapis.com/auth/other';
    await expectLater(
      tokens.refresh('refresh-1'),
      failsWith(PlaceProblem.refused),
    );
    server.scope = 'openid ${CloudApp.google.scopes.first}';
    expect((await tokens.refresh('refresh-1')).access, server.access);
    answer(200, {'access_token': 'a'});
    expect((await tokens.refresh('refresh-1')).access, 'a');
  });

  test('one that is refused is changed for another, and a new refresh token '
      'is kept', () async {
    server.isRotating = true;
    final renewed = <String>[];
    final given = RefreshedTokens(
      tokens,
      'refresh-1',
      onRenewed: (refresh) async => renewed.add(refresh),
    );
    final first = await given.token();
    expect(await given.token(), first);
    expect(server.asked, hasLength(1));
    final second = await given.token(refused: first);
    expect(second, isNot(first));
    expect(await given.token(refused: first), second);
    expect(renewed, hasLength(2));
    expect(renewed.last, server.refresh);
  });

  test('the first token is not changed', () async {
    const first = FirstToken('a');
    expect(await first.token(), 'a');
    await expectLater(
      first.token(refused: 'a'),
      failsWith(PlaceProblem.refused),
    );
  });

  test('reads only an object', () {
    Map<String, Object?> read(int status, String text) => readJson((
      status: status,
      headers: _NoHeaders(),
      bytes: utf8.encode(text),
    ));
    expect(read(200, '{"a":1}'), {'a': 1});
    expect(read(503, '<html>'), isEmpty);
    for (final text in ['[]', '<html>', '']) {
      expect(() => read(200, text), failsWith(PlaceProblem.strange));
    }
  });
}

class _NoHeaders implements HttpHeaders {
  @override
  Never noSuchMethod(Invocation invocation) => throw UnimplementedError();
}
