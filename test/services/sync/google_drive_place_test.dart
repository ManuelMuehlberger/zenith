import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/sync/cloud_tokens.dart';
import 'package:zenith/services/sync/google_drive_place.dart';
import 'package:zenith/services/sync/place.dart';
import 'package:zenith/services/sync/place_http.dart';

import 'cloud_server.dart';
import 'google_server.dart';
import 'place_contract.dart';

Matcher failsWith(PlaceProblem problem) =>
    throwsA(isA<PlaceError>().having((it) => it.problem, 'problem', problem));

void main() {
  late GoogleServer server;
  setUp(() async {
    server = GoogleServer();
    await server.start();
    addTearDown(server.stop);
  });

  GoogleDrivePlace open(String folder) => GoogleDrivePlace(
    server.app,
    RefreshedTokens(TokenServer(server.app), 'refresh-1'),
    folder: folder,
    patience: const PlacePatience(silence: Duration(milliseconds: 300)),
    wait: (_) async {},
  );
  Future<GoogleDrivePlace> found() async => open(await open('').findFolder());

  final bytes = Uint8List.fromList([1, 2, 3]);

  /// Says [reason] to the next call whose request begins with [start].
  void refuse(String start, int status, String reason, {int times = 1}) {
    var left = times;
    server.instead = (request) async {
      if (left == 0 || !'${request.method} ${request.uri}'.startsWith(start)) {
        return false;
      }
      left--;
      CloudServer.say(
        request.response,
        status,
        GoogleServer.errorOf(status, reason),
      );
      await request.response.close();
      return true;
    };
  }

  group('holds the contract of a place', () => holdsPlaceContract(found));

  test('finds the folder again, whatever it is called', () async {
    final id = await open('').findFolder();
    expect(server.folders.single.name, 'Zenith');
    server.folders.single.name = 'My training';
    expect(await open('').findFolder(), id);
    expect(await open('').account(), 'sam@a.example');
  });

  test('of two folders it takes the one from before, or the one with '
      'something in it', () async {
    final first = await open('').findFolder();
    server.unlisted.add('Zenith');
    final second = await open('').findFolder();
    server.unlisted.clear();
    expect(second, isNot(first));
    expect(await open('').findFolder(), first);
    expect(await open('').findFolder(before: second), second);
    await open(second).write('a.zen', bytes);
    expect(await open('').findFolder(), second);
    expect(await open('').findFolder(before: 'other'), second);
  });

  test('a folder that is gone never looks empty', () async {
    final place = await found();
    await place.write('a.zen', bytes);
    final mine = server.items;

    server.items = {};
    await expectLater(place.list(), failsWith(PlaceProblem.gone));
    await expectLater(
      place.write('b.zen', bytes),
      failsWith(PlaceProblem.gone),
    );
    server.items = mine;
    server.folders.single.isTrashed = true;
    await expectLater(place.list(), failsWith(PlaceProblem.gone));
    expect(await open('').findFolder(), isNot(place.folder));
    server.items[place.folder]!.isTrashed = false;
    expect((await place.list()).single.name, 'a.zen');
  });

  test('reads every page of a list, or none', () async {
    final place = await found();
    for (var i = 0; i < 5; i++) {
      await place.write('$i.zen', bytes);
    }
    server.page = 2;
    expect(await place.list(), hasLength(5));
    refuse('GET /drive/v3/files?q', 500, 'backendError', times: 9);
    await expectLater(place.list(), failsWith(PlaceProblem.offline));
    server.instead = (request) async {
      if (!request.uri.queryParameters.containsKey('q')) return false;
      CloudServer.say(request.response, 200, {
        'files': <Object>[],
        'incompleteSearch': true,
      });
      await request.response.close();
      return true;
    };
    await expectLater(place.list(), failsWith(PlaceProblem.offline));
  });

  test('a list that goes round or is none does not count', () async {
    final place = await found();
    for (final json in [
      {'files': <Object>[], 'nextPageToken': 'again'},
      <String, Object>{},
      {
        'files': [
          {'id': 'a'},
        ],
      },
      {
        'files': [
          {'id': '../a', 'name': 'a.zen'},
        ],
      },
    ]) {
      server.instead = (request) async {
        if (!request.uri.queryParameters.containsKey('q')) return false;
        CloudServer.say(request.response, 200, json);
        await request.response.close();
        return true;
      };
      await expectLater(place.list(), failsWith(PlaceProblem.strange));
    }
  });

  test('two files can have one name', () async {
    final place = await found();
    await place.write('a.zen', bytes);
    // The answer to the first try was lost, or it was cut.
    server
      ..add('a.zen', parent: place.folder, content: [1])
      ..add('a.zen', parent: 'other', content: [9, 9, 9, 9]);
    expect(await place.list(), hasLength(2));
    expect(await place.read('a.zen'), bytes);
    expect(await open(place.folder).read('a.zen'), bytes);

    // One goes away between the list and reading.
    server.items.removeWhere(
      (_, item) => item.parent == place.folder && item.content!.length == 3,
    );
    expect(await place.read('a.zen'), [1]);
    await place.write('a.zen', bytes);
    await place.delete('a.zen');
    expect(server.files.single.parent, 'other');
  });

  test('a file that the list does not know yet can be used', () async {
    final place = await found();
    server.unlisted.add('a.zen');
    await place.write('a.zen', bytes);
    expect(await place.list(), isEmpty);
    await place.write('a.zen', bytes);
    expect(await place.read('a.zen'), bytes);
    await place.delete('a.zen');
    expect(server.files, hasLength(1), reason: 'the one before is not known');
  });

  test('a token that ran out is changed in the middle', () async {
    final place = await found();
    await place.write('a.zen', bytes);
    server.expire();
    expect(await place.read('a.zen'), bytes);
    expect(server.asked, hasLength(3));

    server.revoke();
    for (final call in [
      place.list,
      () => place.read('a.zen'),
      () => place.write('b.zen', bytes),
      () => place.delete('a.zen'),
    ]) {
      await expectLater(call(), failsWith(PlaceProblem.refused));
    }
    expect(server.files, hasLength(1));
  });

  test('a full account says so, and one that is busy is asked again', () async {
    final place = await found();
    server.isFull = true;
    await expectLater(
      place.write('a.zen', bytes),
      failsWith(PlaceProblem.full),
    );
    server.isFull = false;
    for (final (status, reason) in [
      (403, 'userRateLimitExceeded'),
      (403, 'rateLimitExceeded'),
      (429, 'rateLimitExceeded'),
      (503, 'backendError'),
    ]) {
      refuse('POST /upload', status, reason);
      await place.write('$status$reason.zen', bytes);
    }
    expect(server.files, hasLength(4));
    refuse('POST /upload', 403, 'domainPolicy');
    await expectLater(
      place.write('a.zen', bytes),
      failsWith(PlaceProblem.refused),
    );
  });

  test('a file that did not arrive is not there', () async {
    final place = await found();
    refuse('PUT', 503, 'backendError');
    await expectLater(
      place.write('a.zen', bytes),
      failsWith(PlaceProblem.offline),
    );
    refuse('PUT', 404, 'notFound');
    await expectLater(
      place.write('a.zen', bytes),
      failsWith(PlaceProblem.offline),
    );
    expect(await place.list(), isEmpty);
  });

  test('sends nothing to another server', () async {
    final place = await found();
    var asked = 0;
    final other = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => other.close(force: true));
    other.listen((request) {
      asked++;
      request.response.close();
    });
    final elsewhere = 'http://127.0.0.1:${other.port}/a';
    final sameDoor = server.address.replaceFirst('127.0.0.1', 'localhost');
    for (final location in [elsewhere, sameDoor, '/a', null]) {
      server.instead = (request) async {
        if (!request.uri.path.startsWith('/upload')) return false;
        if (location != null) {
          request.response.headers.set('location', location);
        }
        await request.response.close();
        return true;
      };
      await expectLater(
        place.write('a.zen', bytes),
        failsWith(PlaceProblem.strange),
      );
    }
    server.instead = (request) async {
      request.response
        ..statusCode = 302
        ..headers.set('location', elsewhere);
      await request.response.close();
      return true;
    };
    await expectLater(place.list(), failsWith(PlaceProblem.strange));
    expect(asked, 0);
    expect(server.requests.where((it) => it.startsWith('PUT')), isEmpty);
  });

  test('an answer that is cut or never ends does not count', () async {
    final place = await found();
    await place.write('a.zen', bytes);
    server.instead = (request) async {
      if (request.uri.queryParameters['alt'] != 'media') return false;
      final socket = await request.response.detachSocket(writeHeaders: false);
      socket.write('HTTP/1.1 200 OK\r\ncontent-length: 9\r\n\r\nabc');
      await socket.flush();
      socket.destroy();
      return true;
    };
    await expectLater(place.read('a.zen'), failsWith(PlaceProblem.offline));
    server.instead = (request) async {
      request.response.write('{"files":');
      await request.response.flush();
      return true;
    };
    await expectLater(place.list(), failsWith(PlaceProblem.offline));
  });

  test('takes only plain names', () async {
    final place = await found();
    for (final name in ["a' or name = 'b", '../a', '.hidden']) {
      await expectLater(place.read(name), failsWith(PlaceProblem.strange));
      await expectLater(
        place.write(name, bytes),
        failsWith(PlaceProblem.strange),
      );
      await expectLater(place.delete(name), failsWith(PlaceProblem.strange));
    }
    // What a person puts there is left alone.
    server.add('my photo.jpg', parent: place.folder, content: bytes);
    expect(await place.list(), isEmpty);
  });

  test('a token is in no address and in no error', () async {
    final place = await found();
    await place.write('a.zen', bytes);
    await place.list();
    server.revoke();
    Object? error;
    try {
      await place.list();
    } catch (caught) {
      error = caught;
    }
    for (final word in ['access-', 'refresh-', 'sam@']) {
      expect('$error ${server.requests}', isNot(contains(word)));
    }
  });
}
