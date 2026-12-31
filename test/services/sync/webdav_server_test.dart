import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/sync/place.dart';
import 'package:zenith/services/sync/place_http.dart';
import 'package:zenith/services/sync/sync_engine.dart';
import 'package:zenith/services/sync/webdav_address.dart';
import 'package:zenith/services/sync/webdav_place.dart';

import 'dav_server.dart';
import 'place_contract.dart';
import 'random_edits.dart';
import 'sync_phones.dart';
import 'sync_world.dart';

/// Phones that sync over a WebDAV server. With
/// `--dart-define=DAV=http://127.0.0.1:18080/dav` and
/// `--dart-define=DAV_LOGIN=name:password` also over that one, which has to be
/// empty and on this computer.
void main() {
  const address = String.fromEnvironment('DAV');
  const login = String.fromEnvironment('DAV_LOGIN');
  final lab = PhoneLab();
  late DavServer server;
  final places = <WebDavPlace>[];

  setUp(() async {
    await lab.setUp();
    // The tests of widgets answer every request themselves otherwise.
    HttpOverrides.global = null;
    server = await DavServer.start();
  });
  tearDown(() async {
    for (final place in places) {
      place.close();
    }
    places.clear();
    await server.stop();
    await lab.tearDown();
  });

  WebDavPlace open(String address, String login) {
    final split = login.indexOf(':');
    final place = WebDavPlace(
      WebDavAddress.parse(address).address!,
      name: login.substring(0, split),
      password: login.substring(split + 1),
      patience: const PlacePatience(
        connect: Duration(seconds: 2),
        silence: Duration(seconds: 2),
        call: Duration(seconds: 10),
      ),
    );
    places.add(place);
    return place;
  }

  Future<void> syncAll(
    int seed, {
    required int rounds,
    required WebDavPlace Function() place,
    void Function({required bool fails})? setFaults,
  }) async {
    final world = SyncWorld(lab, seed);
    final phones = [await world.phone('a'), await world.phone('b')];
    await setUpProfile(phones.first.phone);
    for (final phone in phones) {
      phone.engine = SyncEngine(place(), phone.around);
    }
    setFaults?.call(fails: true);
    for (var i = 0; i < rounds; i++) {
      final phone = phones[world.random.nextInt(2)];
      world.time = world.time.add(const Duration(minutes: 5));
      await phone.edit();
      try {
        await phone.syncAnswering();
      } on PlaceError {
        // Tried again later.
      }
    }
    setFaults?.call(fails: false);
    // Finishes a workout, as nothing new is shown during one.
    for (final phone in phones) {
      phone.isRunning = false;
    }
    await world.settle();
    expectSameContent(await phones[1].content, await phones[0].content);
    for (final phone in phones) {
      expect((await phone.sync()).isChanged, isFalse);
    }
  }

  for (final seed in [1, 2, 3, 4]) {
    test('two phones have the same in the end, seed $seed', () async {
      final faults = _Faults(server, Random(seed));
      await syncAll(
        seed,
        rounds: 25,
        place: () => open(server.address, DavServer.login),
        setFaults: ({required fails}) =>
            server.instead = fails ? faults.answer : null,
      );
      expect(faults.count, greaterThan(5));
    });
  }

  if (address.isEmpty) return;
  group('a real server', () {
    Future<WebDavPlace> cleared() async {
      final place = open(address, login);
      for (final file in await place.list()) {
        await place.delete(file.name);
      }
      return place;
    }

    holdsPlaceContract(cleared);

    test('a wrong password is said', () async {
      final place = open(address, '${login.split(':').first}:wrong');
      for (final call in [
        place.list,
        () => place.read('a.zen'),
        () => place.delete('a.zen'),
      ]) {
        await expectLater(
          call(),
          throwsA(
            isA<PlaceError>().having(
              (it) => it.problem,
              'problem',
              PlaceProblem.refused,
            ),
          ),
        );
      }
    });

    test('a folder that is not there is said', () async {
      await expectLater(
        open('$address/none/there', login).list(),
        throwsA(isA<PlaceError>()),
      );
    });

    test('two phones have the same in the end', () async {
      await cleared();
      await syncAll(7, rounds: 40, place: () => open(address, login));
      final files = await open(address, login).list();
      expect(files, isNotEmpty);
      expect(files.map((file) => file.size), everyElement(isNotNull));
    });
  });
}

/// Every third request fails, in all ways that servers know.
class _Faults {
  _Faults(this._server, this._random);

  final DavServer _server;
  final Random _random;
  int count = 0;

  Future<bool> answer(HttpRequest request) async {
    if (_random.nextInt(3) != 0) return false;
    count++;
    final name = request.uri.pathSegments.last;
    final body = [await for (final piece in request) ...piece];
    final response = request.response;
    if (request.method == 'PUT' && _random.nextBool()) {
      // Stored in part or not at all, and said to be fine or not.
      final size = _random.nextInt(body.length);
      if (_random.nextBool()) {
        _server.files[name] = Uint8List.fromList(body.sublist(0, size));
      }
      response.statusCode = _random.nextBool() ? 201 : 500;
    } else if (request.method == 'GET' && _random.nextBool()) {
      final whole = _server.files[name] ?? [1];
      response.add(whole.sublist(0, _random.nextInt(whole.length)));
    } else {
      switch (_random.nextInt(4)) {
        case 0:
          response.statusCode = [401, 429, 500, 503][_random.nextInt(4)];
        case 1:
          response.headers.contentType = ContentType.html;
          response.write('<html>Sign in</html>');
        case 2:
          (await response.detachSocket(writeHeaders: false)).destroy();
          return true;
        default:
          response
            ..statusCode = 207
            ..write(multistatus([folderEntry('/dav/Zenith/')]));
      }
    }
    await response.close();
    return true;
  }
}
