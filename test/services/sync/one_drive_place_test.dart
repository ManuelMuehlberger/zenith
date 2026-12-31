import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/sync/cloud_tokens.dart';
import 'package:zenith/services/sync/one_drive_place.dart';
import 'package:zenith/services/sync/place.dart';
import 'package:zenith/services/sync/place_http.dart';

import 'cloud_server.dart';
import 'microsoft_server.dart';
import 'place_contract.dart';

Matcher failsWith(PlaceProblem problem) =>
    throwsA(isA<PlaceError>().having((it) => it.problem, 'problem', problem));

void main() {
  late MicrosoftServer server;
  setUp(() async {
    server = MicrosoftServer();
    await server.start();
    addTearDown(server.stop);
  });

  OneDrivePlace open(String folder) => OneDrivePlace(
    server.app,
    RefreshedTokens(TokenServer(server.app), 'refresh-1'),
    folder: folder,
    patience: const PlacePatience(silence: Duration(milliseconds: 300)),
    wait: (_) async {},
  );
  Future<OneDrivePlace> found() async => open((await open('').root()).id);

  final bytes = Uint8List.fromList([1, 2, 3]);

  /// Answers the calls whose request begins with [start].
  void say(String start, int status, Object json, {int times = 1}) {
    var left = times;
    server.instead = (request) async {
      if (left == 0 || !'${request.method} ${request.uri}'.startsWith(start)) {
        return false;
      }
      left--;
      CloudServer.say(request.response, status, json);
      await request.response.close();
      return true;
    };
  }

  group('holds the contract of a place', () => holdsPlaceContract(found));

  test('knows the folder of the account, and the name of the person', () async {
    expect(await open('').root(), (id: 'F4B5!1', owner: 'Sam'));
    server.owner = null;
    expect(await open('').root(), (id: 'F4B5!1', owner: ''));
    say('GET', 200, {'name': 'Zenith'});
    await expectLater(open('').root(), failsWith(PlaceProblem.strange));
  });

  test('another folder never looks empty', () async {
    final place = await found();
    await place.write('a.zen', bytes);
    // It was deleted, and OneDrive made another one. Or it is another account.
    server
      ..folder = 'F4B5!7'
      ..files = {};
    await expectLater(place.list(), failsWith(PlaceProblem.gone));
    await expectLater(open('').list(), failsWith(PlaceProblem.gone));
  });

  test('reads every page of a list, or none', () async {
    final place = await found();
    for (var i = 0; i < 5; i++) {
      await place.write('$i.zen', bytes);
    }
    server.page = 2;
    expect(await place.list(), hasLength(5));
    say(
      r'GET /v1.0/me/drive/special/approot/children?%24skip',
      503,
      const <String, Object>{},
      times: 9,
    );
    await expectLater(place.list(), failsWith(PlaceProblem.offline));
    const children = 'GET /v1.0/me/drive/special/approot/children';
    for (final json in [
      <String, Object>{},
      {'value': <Object>[], '@odata.nextLink': 'https://b.example/next'},
      {'value': <Object>[], '@odata.nextLink': 7},
      {'value': <Object>[], '@odata.nextLink': '${server.address}/again'},
    ]) {
      say(children, 200, json);
      if ('$json'.contains('again')) {
        server.instead = (request) async {
          if (!'${request.uri}'.contains(RegExp('children|again'))) {
            return false;
          }
          CloudServer.say(request.response, 200, json);
          await request.response.close();
          return true;
        };
      }
      await expectLater(place.list(), failsWith(PlaceProblem.strange));
    }
  });

  test('a file is read without the token', () async {
    final place = await found();
    await place.write('a.zen', bytes);
    expect(await place.read('a.zen'), bytes);
    expect(server.requests.last, startsWith('GET /open/a.zen'));
    expect(server.seen.last, isNull);
    server.instead = (request) async {
      request.response
        ..statusCode = 302
        ..headers.set('location', 'ftp://b.example/a.zen');
      await request.response.close();
      return true;
    };
    await expectLater(place.read('a.zen'), failsWith(PlaceProblem.strange));
  });

  test('only a file with a plain name is one of the app', () async {
    final place = await found();
    say('GET /v1.0/me/drive/special/approot/children', 200, {
      'value': [
        {'name': 'a.zen', 'size': 3, 'file': <String, Object>{}},
        {'name': 'folder', 'size': 3, 'folder': <String, Object>{}},
        {'name': 'my photo.jpg', 'size': 3, 'file': <String, Object>{}},
      ],
    });
    expect(await place.list(), [(name: 'a.zen', size: 3)]);
    for (final name in ['../a.zen', 'a:/b', '.hidden']) {
      await expectLater(place.read(name), failsWith(PlaceProblem.strange));
      await expectLater(
        place.write(name, bytes),
        failsWith(PlaceProblem.strange),
      );
      await expectLater(place.delete(name), failsWith(PlaceProblem.strange));
    }
  });

  test('says what is wrong with the account', () async {
    final place = await found();
    for (final (status, code, problem) in [
      (507, 'insufficientStorage', PlaceProblem.full),
      (403, 'quotaLimitReached', PlaceProblem.full),
      (403, 'accessDenied', PlaceProblem.refused),
      (404, 'itemNotFound', PlaceProblem.gone),
      (400, 'invalidRequest', PlaceProblem.strange),
    ]) {
      say('PUT', status, MicrosoftServer.errorOf(code));
      await expectLater(place.write('a.zen', bytes), failsWith(problem));
    }
    say('PUT', 429, MicrosoftServer.errorOf('activityLimitReached'));
    await place.write('a.zen', bytes);
    expect(server.files.keys, ['a.zen']);
  });

  test('a token that ran out is changed in the middle', () async {
    final place = await found();
    await place.write('a.zen', bytes);
    server.expire();
    expect(await place.read('a.zen'), bytes);
    server.revoke();
    for (final call in [
      place.list,
      () => place.read('a.zen'),
      () => place.write('b.zen', bytes),
      () => place.delete('a.zen'),
    ]) {
      await expectLater(call(), failsWith(PlaceProblem.refused));
    }
    expect(server.files.keys, ['a.zen']);
  });

  test('an answer that is cut does not count', () async {
    final place = await found();
    server.instead = (request) async {
      final socket = await request.response.detachSocket(writeHeaders: false);
      socket.write('HTTP/1.1 200 OK\r\ncontent-length: 9\r\n\r\n{"a');
      await socket.flush();
      socket.destroy();
      return true;
    };
    await expectLater(place.read('a.zen'), failsWith(PlaceProblem.offline));
    await expectLater(place.list(), failsWith(PlaceProblem.offline));
  });
}
