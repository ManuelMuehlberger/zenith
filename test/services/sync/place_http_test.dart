import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/sync/place.dart';
import 'package:zenith/services/sync/place_http.dart';

/// More of it is tried through the places, above all in webdav_place_test.dart.
void main() {
  late HttpServer server;
  late PlaceHttp http;
  late FutureOr<void> Function(HttpRequest request) answer;
  final asked = <String>[];
  setUp(() async {
    HttpOverrides.global = null;
    asked.clear();
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      asked.add('${request.uri.path} ${request.headers.value('secret')}');
      try {
        await answer(request);
        await request.response.close();
      } on IOException {
        // The other side left.
      }
    });
    http = PlaceHttp(
      patience: const PlacePatience(
        connect: Duration(milliseconds: 300),
        silence: Duration(milliseconds: 300),
        call: Duration(seconds: 2),
      ),
    );
    addTearDown(() async {
      http.close();
      await server.close(force: true);
    });
  });

  Uri at(String path) => Uri.parse('http://127.0.0.1:${server.port}/$path');
  Matcher failsWith(PlaceProblem problem) =>
      throwsA(isA<PlaceError>().having((it) => it.problem, 'problem', problem));

  test('gives back what a server says, good or not', () async {
    answer = (request) => request.response
      ..statusCode = request.uri.path == '/a' ? 200 : 429
      ..headers.set('retry-after', '3')
      ..write('text');
    final good = await http.call('GET', at('a'));
    expect((good.status, String.fromCharCodes(good.bytes)), (200, 'text'));
    final bad = await http.call('GET', at('b'));
    expect((bad.status, String.fromCharCodes(bad.bytes)), (429, 'text'));
    expect(bad.headers.value('retry-after'), '3');
  });

  test('goes on only where it may, with what it may take along', () async {
    answer = (request) {
      if (request.uri.path == '/b') return;
      request.response
        ..statusCode = 302
        ..headers.set('location', '/b');
    };
    const headers = {'secret': 'token'};
    await expectLater(
      http.call('GET', at('a'), headers: headers),
      failsWith(PlaceProblem.strange),
    );
    expect(asked, ['/a token']);
    asked.clear();
    final last = await http.call(
      'GET',
      at('a'),
      headers: headers,
      onward: (from, to) => to.path == '/b' ? const {} : null,
    );
    expect(last.status, 200);
    expect(asked, ['/a token', '/b null']);
  });

  test('an answer has an end', () async {
    answer = (request) => request.response.add(List.filled(100, 1));
    await expectLater(
      http.call('GET', at('a'), most: 99),
      failsWith(PlaceProblem.strange),
    );
    answer = (request) => Completer<void>().future;
    await expectLater(
      http.call('GET', at('a')),
      failsWith(PlaceProblem.offline),
    );
  });
}
