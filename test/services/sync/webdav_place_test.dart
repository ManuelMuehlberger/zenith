import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/sync/place.dart';
import 'package:zenith/services/sync/place_http.dart';
import 'package:zenith/services/sync/webdav_address.dart';
import 'package:zenith/services/sync/webdav_place.dart';

import 'dav_server.dart';
import 'place_contract.dart';

/// A server of the own is a real one here, but it answers whatever a test says.
/// Real WebDAV servers are tried by hand, see webdav_server_test.dart.
void main() {
  late DavServer server;
  late WebDavPlace place;
  final places = <WebDavPlace>[];

  WebDavPlace open(
    String address, {
    String login = DavServer.login,
    int mostBytes = 100000,
    Duration call = const Duration(milliseconds: 700),
    Future<List<InternetAddress>> Function(String host) lookUp =
        InternetAddress.lookup,
  }) {
    final [name, ...password] = login.split(':');
    final place = WebDavPlace(
      WebDavAddress.parse(address).address!,
      name: name,
      password: password.join(':'),
      patience: PlacePatience(
        connect: const Duration(milliseconds: 500),
        silence: const Duration(milliseconds: 200),
        call: call,
      ),
      mostBytes: mostBytes,
      lookUp: lookUp,
    );
    places.add(place);
    return place;
  }

  setUp(() async {
    server = await DavServer.start();
    place = open(server.address);
  });
  tearDown(() async {
    for (final place in places) {
      place.close();
    }
    places.clear();
    await server.stop();
  });

  Future<void> expectFails(
    Future<void> Function() call,
    PlaceProblem problem, [
    String? reason,
  ]) => expectLater(
    call(),
    throwsA(
      isA<PlaceError>()
          .having((it) => it.problem, 'problem', problem)
          .having(
            (it) => '$it',
            'text',
            // Not a word of what a server said, or of who asked.
            'PlaceError: ${problem.name}',
          ),
    ),
    reason: reason,
  );

  /// Every kind of call.
  final bytes = Uint8List.fromList([1, 2, 3]);
  Map<String, Future<void> Function()> calls() => {
    'list': place.list,
    'read': () => place.read('a.zen'),
    'write': () => place.write('a.zen', bytes),
    'delete': () => place.delete('a.zen'),
  };

  void answer(
    int status, {
    List<int> body = const [],
    Map<String, String> headers = const {},
  }) => server.instead = (request) async {
    await request.drain<void>();
    final response = request.response..statusCode = status;
    headers.forEach(response.headers.set);
    response.add(body);
    await response.close();
    return true;
  };

  group('keeps files', () => holdsPlaceContract(() async => place));

  group('the first call', () {
    test('makes the folder', () async {
      server.hasFolder = false;
      expect(await place.list(), isEmpty);
      expect(server.requests, ['PROPFIND /dav/Zenith/', 'MKCOL /dav/Zenith/']);
      await place.write('a.zen', bytes);
      expect(await place.read('a.zen'), bytes);
    });

    test('is fine if another phone makes it at the same time', () async {
      server
        ..hasFolder = false
        ..instead = (request) async {
          if (request.method == 'MKCOL') server.hasFolder = true;
          return false;
        };
      expect(await place.list(), isEmpty);
    });

    test('says so if the folder around it is not there', () async {
      server
        ..hasFolder = false
        ..instead = (request) async {
          if (request.method != 'MKCOL') return false;
          request.response.statusCode = 409;
          await request.response.close();
          return true;
        };
      await expectFails(place.list, PlaceProblem.gone);
    });
  });

  test('a wrong password is said, and never tried a second time', () async {
    place = open(server.address, login: 'sam:wrong');
    for (final call in calls().values) {
      server.requests.clear();
      await expectFails(call, PlaceProblem.refused);
      expect(server.requests, hasLength(1));
    }
  });

  test('a server without a way for the password is not a wrong one', () async {
    for (final (ways, problem) in const [
      (['Digest realm="Basic, basic", nonce="x"'], PlaceProblem.unsupported),
      (['Negotiate', 'Bearer realm="a \\", basic"'], PlaceProblem.unsupported),
      (['Digest realm="x", BASIC realm="x"'], PlaceProblem.refused),
      (['Digest realm="x"', 'Basic realm="x"'], PlaceProblem.refused),
      (['basic'], PlaceProblem.refused),
    ]) {
      server.instead = (request) async {
        for (final way in ways) {
          request.response.headers.add('www-authenticate', way);
        }
        request.response.statusCode = 401;
        await request.response.close();
        return true;
      };
      for (final MapEntry(key: name, value: call) in calls().entries) {
        await expectFails(call, problem, '$name $ways');
      }
    }
  });

  test('every status that means trouble, for every call', () async {
    for (final (status, problem) in [
      (401, PlaceProblem.refused),
      (403, PlaceProblem.refused),
      (507, PlaceProblem.full),
      (413, PlaceProblem.full),
      (408, PlaceProblem.offline),
      (423, PlaceProblem.offline),
      (429, PlaceProblem.offline),
      (500, PlaceProblem.offline),
      (502, PlaceProblem.offline),
      (503, PlaceProblem.offline),
      (504, PlaceProblem.offline),
      (400, PlaceProblem.strange),
      (412, PlaceProblem.strange),
      (418, PlaceProblem.strange),
      (304, PlaceProblem.strange),
      (206, PlaceProblem.strange),
    ]) {
      answer(status, body: utf8.encode('secret of the server'));
      for (final MapEntry(key: name, value: call) in calls().entries) {
        await expectFails(call, problem, '$name $status');
      }
    }
  });

  group('a server that answers something else', () {
    test('a page to sign in, said to be fine', () async {
      answer(
        200,
        body: utf8.encode('<!DOCTYPE html><html>Sign in</html>'),
        headers: {'content-type': 'text/html; charset=utf-8'},
      );
      await expectFails(place.list, PlaceProblem.strange);
      await expectFails(() => place.read('a.zen'), PlaceProblem.strange);
      answer(207, body: utf8.encode('<!DOCTYPE html><html>Sign in</html>'));
      await expectFails(place.list, PlaceProblem.strange);
    });

    test('things that are not text, or not XML', () async {
      for (final body in [
        <int>[],
        [0, 255, 254, 0, 13],
        utf8.encode('{}'),
        utf8.encode('<a>'),
      ]) {
        answer(207, body: body);
        await expectFails(place.list, PlaceProblem.strange);
      }
    });

    test('names that lead elsewhere are never asked for', () async {
      answer(
        207,
        body: utf8.encode(
          multistatus([
            folderEntry('/dav/Zenith/'),
            fileEntry('http://evil.example/dav/Zenith/a.zen', 3),
            fileEntry('/dav/Zenith/..%2F..%2Fb.zen', 3),
            fileEntry('/dav/Zenith/../c.zen', 3),
          ]),
        ),
      );
      final listed = await place.list();
      expect(listed, [(name: 'a.zen', size: 3)]);
      server
        ..instead = null
        ..files['a.zen'] = bytes
        ..requests.clear();
      // From this server, as only the name counts.
      await place.read('a.zen');
      expect(server.requests, ['GET /dav/Zenith/a.zen']);
      for (final name in [
        '../b.zen',
        'x/b',
        '',
        '..',
        '/etc',
        'a?b',
        'a%2Fb',
      ]) {
        await expectFails(() => place.read(name), PlaceProblem.strange);
        await expectFails(() => place.write(name, bytes), PlaceProblem.strange);
        await expectFails(() => place.delete(name), PlaceProblem.strange);
      }
      expect(server.requests, hasLength(1));
    });
  });

  group('sent to another address', () {
    Future<void> expectStays(String location, {int status = 307}) async {
      answer(status, headers: {'location': location});
      for (final call in calls().values) {
        server.requests.clear();
        await expectFails(call, PlaceProblem.strange, location);
        expect(server.requests, hasLength(1));
      }
    }

    test('the password goes to no other server', () async {
      final other = await DavServer.start();
      addTearDown(other.stop);
      for (final status in [301, 302, 307, 308]) {
        await expectStays('${other.address}/Zenith/a.zen', status: status);
      }
      await expectStays('//127.0.0.1:${other.port}/dav/Zenith/a.zen');
      await expectStays('http://localhost:${server.port}/dav/Zenith/');
      await expectStays('https://127.0.0.1:${server.port}/dav/Zenith/');
      await expectStays('http://x:y@127.0.0.1:${server.port}/dav/');
      await expectStays('ftp://127.0.0.1:${server.port}/dav/');
      await expectStays('http://[');
      await expectStays('', status: 303);
      expect(other.requests, isEmpty);
    });

    test('of the same server is followed, as some want a slash', () async {
      var count = 0;
      server.instead = (request) async {
        if (request.uri.path != '/dav/Zenith/a.zen') return false;
        count++;
        await request.drain<void>();
        request.response
          ..statusCode = 308
          ..headers.set('location', '/dav/Zenith/b.zen');
        await request.response.close();
        return true;
      };
      await place.write('a.zen', bytes);
      expect(await place.read('a.zen'), bytes);
      expect(server.files, {'b.zen': bytes});
      expect(count, 2);
    });

    test('in a circle ends', () async {
      answer(307, headers: {'location': '/dav/Zenith/'});
      await expectFails(place.list, PlaceProblem.strange);
      expect(server.requests, hasLength(4));
    });
  });

  group('an answer without an end', () {
    Future<void> endless(HttpRequest request, int status, {int? size}) async {
      final response = request.response..statusCode = status;
      if (size != null) response.contentLength = size;
      await response.addStream(
        Stream.periodic(
          const Duration(milliseconds: 1),
          (_) => List.filled(10000, 65),
        ).takeWhile((_) => server.isOpen),
      );
    }

    test('that is too large ends at the limit', () async {
      server.instead = (request) async {
        await endless(request, 200);
        return true;
      };
      final watch = Stopwatch()..start();
      await expectFails(() => place.read('a.zen'), PlaceProblem.strange);
      // At the limit, and not when the time was up.
      expect(watch.elapsed, lessThan(const Duration(milliseconds: 600)));
      // What is wrong counts, however much is said about it.
      server.instead = (request) async {
        await endless(request, 403);
        return true;
      };
      for (final call in calls().values) {
        await expectFails(call, PlaceProblem.refused);
      }
    });

    test('that says it is too large is not read', () async {
      answer(200, body: List.filled(100001, 1));
      await expectFails(() => place.read('a.zen'), PlaceProblem.strange);
      answer(200, body: List.filled(100000, 1));
      expect(await place.read('a.zen'), hasLength(100000));
      // It is refused before the first byte of it came.
      final never = Completer<void>();
      addTearDown(never.complete);
      server.instead = (request) async {
        request.response
          ..contentLength = 1 << 40
          ..bufferOutput = false
          ..add([1]);
        await never.future;
        return true;
      };
      await expectFails(() => place.read('a.zen'), PlaceProblem.strange);
    });

    test('that is silent, at first or later', () async {
      final never = Completer<void>();
      addTearDown(never.complete);
      place = open(server.address, call: const Duration(minutes: 1));
      final watch = Stopwatch()..start();
      for (final isLater in [false, true]) {
        server.instead = (request) async {
          if (isLater) {
            request.response
              ..statusCode = request.method == 'PROPFIND' ? 207 : 200
              ..bufferOutput = false
              ..add([60]);
          }
          await never.future;
          return true;
        };
        for (final MapEntry(key: name, value: call) in calls().entries) {
          await expectFails(call, PlaceProblem.offline, '$name $isLater');
        }
      }
      expect(watch.elapsed, lessThan(const Duration(seconds: 30)));
    });

    test('that comes a byte at a time', () async {
      server.instead = (request) async {
        request.response.bufferOutput = false;
        while (server.isOpen) {
          request.response.add([65]);
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
        return true;
      };
      await expectFails(() => place.read('a.zen'), PlaceProblem.offline);
    });

    test('that is packed small and grows is not unpacked', () async {
      answer(
        200,
        body: gzip.encode(List.filled(5000000, 0)),
        headers: {'content-encoding': 'gzip'},
      );
      await expectFails(() => place.read('a.zen'), PlaceProblem.strange);
    });

    test('that breaks off', () async {
      server.instead = (request) async {
        final socket = await request.response.detachSocket(writeHeaders: false);
        socket.write('HTTP/1.1 200 OK\r\ncontent-length: 100\r\n\r\nabc');
        await socket.flush();
        socket.destroy();
        return true;
      };
      await expectFails(() => place.read('a.zen'), PlaceProblem.offline);
    });
  });

  group('the way there', () {
    test('no server', () async {
      await server.stop();
      for (final call in calls().values) {
        await expectFails(call, PlaceProblem.offline);
      }
    });

    test('a server that cannot prove who it is hears nothing', () async {
      final context = SecurityContext()
        ..useCertificateChainBytes(utf8.encode(certificate))
        ..usePrivateKeyBytes(utf8.encode(certificateKey));
      final other = await DavServer.start(secure: context);
      addTearDown(other.stop);
      place = open(other.address);
      for (final call in calls().values) {
        await expectFails(call, PlaceProblem.notSafe);
      }
      expect(other.requests, isEmpty);

      // The same server, on a phone that trusts it.
      await HttpOverrides.runWithHttpOverrides(() async {
        place = open(other.address);
        await place.write('a.zen', bytes);
        expect(await place.read('a.zen'), bytes);
      }, _Trusting());
    });

    test('no encryption where some was expected', () async {
      place = open(server.address.replaceFirst('http', 'https'));
      await expectFails(place.list, PlaceProblem.offline);
      expect(server.requests, isEmpty);
    });

    test('a name of the own network that leads out of it', () async {
      final asked = <String>[];
      place = open(
        'http://nas:${server.port}/dav',
        lookUp: (host) async {
          asked.add(host);
          return [InternetAddress('93.184.216.34')];
        },
      );
      await expectFails(place.list, PlaceProblem.notSafe);
      expect(asked, ['nas']);
      // And one that stays in it.
      place = open(
        'http://nas:${server.port}/dav',
        lookUp: (_) async => [
          InternetAddress('93.184.216.34'),
          InternetAddress.loopbackIPv4,
        ],
      );
      expect(await place.list(), isEmpty);
    });
  });

  test('the password is in one header and nowhere else', () async {
    final lines = <String>[];
    server.instead = (request) async {
      lines.add('${request.uri}');
      request.headers.forEach((name, values) {
        if (name != 'authorization') lines.add('$name: $values');
      });
      return false;
    };
    await runZoned(
      () async {
        await place.write('a.zen', bytes);
        await place.list();
        await place.read('a.zen');
        await place.delete('a.zen');
        answer(500);
        await expectFails(place.list, PlaceProblem.offline);
      },
      zoneSpecification: ZoneSpecification(
        print: (_, _, _, line) => lines.add(line),
      ),
    );
    lines.add('$place');
    expect(lines, isNot(isEmpty));
    final code = base64Encode(utf8.encode(DavServer.login));
    expect(server.logins.toSet(), {'Basic $code'});
    for (final word in ['sam', 'pass', 'w%C3%B6rd', code, 'dart', 'flutter']) {
      expect('$lines'.toLowerCase(), isNot(contains(word.toLowerCase())));
    }
  });
}

class _Trusting extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) =>
      super.createHttpClient(
        SecurityContext()
          ..setTrustedCertificatesBytes(utf8.encode(certificate)),
      );
}
