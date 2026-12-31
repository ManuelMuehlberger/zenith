import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/auto_backup.dart';
import 'package:zenith/services/sync/book_lock.dart';
import 'package:zenith/services/sync/cloud_app.dart';
import 'package:zenith/services/sync/place.dart';
import 'package:zenith/services/sync/sync_jobs.dart';
import 'package:zenith/services/sync/sync_secrets.dart';
import 'package:zenith/services/sync/sync_worker.dart';
import 'package:zenith/services/sync/unlock.dart';
import 'package:zenith/services/sync/worker_engine.dart';

import 'fake_folders.dart';
import 'fake_sign_in.dart';
import 'google_server.dart';
import 'microsoft_server.dart';
import 'sync_phones.dart';
import 'sync_world.dart';
import 'synced_app.dart' show FakeSecrets;
import 'worker_harness.dart';

/// Every call of a place, from inside an isolate.
SyncWork<List<int>> _roundTrip(PlaceMaker place, String name) => (tools) async {
  final open = place(tools);
  await open.write(name, Uint8List.fromList([1, 2, 3]));
  final read = await open.read(name);
  await open.delete(name);
  return read;
};

/// The whole way is tested in auto_backup_setup_test.dart.
void main() {
  final lab = PhoneLab();
  setUp(lab.setUp);
  tearDown(lab.tearDown);

  test('only an address that can be used gives a place', () {
    PlaceMaker? to(String address) => SyncJobs.placeOf((
      place: BackupPlace.server,
      address: address,
      name: 'sam',
      password: 'pass',
    ));
    expect(to('http://cloud.example'), isNull);
    expect(to('https://cloud.example'), isNotNull);
  });

  test('a picked folder is opened from the isolate', () async {
    final folder = Directory('${lab.folder.path}/cloud')..createSync();
    final folders = FakeFolders(folder);
    final phone = await SyncWorld(lab, 1).phone('a');
    final worker = workerOf(phone, folders: folders);
    final login = await worker.run(
      SyncJobs.markFolder((name: 'Backups', bookmark: folders.bookmark)),
    );
    expect((login.place, login.name), (BackupPlace.folder, 'Backups'));
    final place = SyncJobs.placeOf(login)!;
    expect(await worker.run(SyncJobs.look(place)), isEmpty);
    final sent = await worker.run(_roundTrip(place, 'a.zen'));
    expect(sent, [1, 2, 3]);
    folders.problem = PlaceProblem.offline;
    await expectLater(
      worker.run(SyncJobs.look(place)),
      throwsA(isA<PlaceError>()),
    );
    folders.problem = null;
    folders.hidden.addAll([
      for (final file in folder.listSync()) file.uri.pathSegments.last,
    ]);
    await expectLater(
      worker.run(SyncJobs.look(place)),
      throwsA(isA<PlaceError>()),
      reason: 'not empty',
    );
  });

  group('a folder in Google Drive', () {
    late GoogleServer server;
    late CloudApps apps;
    setUp(() async {
      server = GoogleServer();
      await server.start();
      addTearDown(server.stop);
      apps = CloudApps(google: server.app);
    });

    Future<SyncLogin> found(SyncWorker worker, {String? refresh}) => worker.run(
      SyncJobs.findGoogleDrive(server.app, (
        access: server.give(),
        refresh: refresh,
      ), before: ''),
    );

    test('is opened with a refresh token or by the phone', () async {
      final phone = await SyncWorld(lab, 1).phone('a');
      final google = FakeGoogle(server);
      final worker = workerOf(phone, google: google);
      for (final refresh in [server.refresh, null]) {
        final login = await found(worker, refresh: refresh);
        expect(
          (login.place, login.name, login.password),
          (BackupPlace.googleDrive, 'sam@a.example', refresh ?? ''),
        );
        final place = SyncJobs.placeOf(login, apps: apps)!;
        expect(await worker.run(SyncJobs.look(place)), isEmpty);
        expect(await worker.run(_roundTrip(place, 'a.zen')), [1, 2, 3]);
      }
      expect(server.folders, hasLength(1));
      expect(google.calls, hasLength(2));
    });
  });

  test(
    'the folder of the app in OneDrive is opened from the isolate',
    () async {
      final server = MicrosoftServer();
      await server.start();
      addTearDown(server.stop);
      final worker = workerOf(await SyncWorld(lab, 1).phone('a'));
      final login = await worker.run(
        SyncJobs.findOneDrive(server.app, (
          access: server.give(),
          refresh: server.refresh,
        )),
      );
      expect(login, (
        place: BackupPlace.oneDrive,
        address: 'F4B5!1',
        name: 'Sam',
        password: 'refresh-1',
      ));
      final place = SyncJobs.placeOf(
        login,
        apps: CloudApps(microsoft: server.app),
      )!;
      expect(await worker.run(SyncJobs.look(place)), isEmpty);
      expect(await worker.run(_roundTrip(place, 'a.zen')), [1, 2, 3]);
    },
  );

  test('each new refresh token takes the place of the one before', () async {
    final server = GoogleServer()..isRotating = true;
    await server.start();
    addTearDown(server.stop);
    final kept = FakeSecrets();
    final phone = await SyncWorld(lab, 1).phone('a');
    final worker = SyncWorker(
      () async => WorkerNeeds(
        database: () async => phone.phone.db,
        secrets: kept,
        moment: () => (isWorkoutRunning: false, mayShow: false),
        now: () => phone.now,
        phone: 'a',
        app: '1',
      ),
      isApart: false,
    );
    final login = await worker.run(
      SyncJobs.findGoogleDrive(server.app, (
        access: server.give(),
        refresh: server.refresh,
      ), before: ''),
    );
    final place = SyncJobs.placeOf(login, apps: CloudApps(google: server.app))!;
    await worker.run((tools) async {
      await tools.secrets.keepLogin(login);
      final drive = place(tools);
      for (var i = 0; i < 2; i++) {
        server.expire();
        await drive.list();
        expect(
          (await tools.secrets.login())!.password,
          allOf(server.refresh, isNot(login.password)),
        );
      }
    });

    // Turned off, or set up anew meanwhile.
    kept.values.clear();
    await worker
        .run((tools) => place(tools).list())
        .catchError((_) => const <PlaceFile>[]);
    expect(kept.values, isEmpty);
  });

  test('each step can be sent to an isolate and back', () async {
    final folder = Directory('${lab.folder.path}/place')..createSync();
    final phone = await SyncWorld(lab, 1).phone('a');
    final worker = workerOf(phone);
    final place = folderPlace(folder);
    final started = SyncWorker.started;
    final made = await worker.run(
      SyncJobs.protect(
        'correct horse',
        hardness: const Hardness(memory: 8, rounds: 1),
      ),
    );
    final (:opened, :problem) = await worker.run(
      SyncJobs.unlock(place, made.book, 'correct horse'),
    );
    expect((opened, problem), (null, UnlockProblem.nothing));
    expect(
      await worker.run(SyncJobs.openWith(place, made.book, made.opened.key)),
      isNull,
    );
    expect(await worker.run(SyncJobs.look(place)), isEmpty);
    expect(await worker.run(SyncJobs.days(place)), isEmpty);
    await worker.run(SyncJobs.note);
    expect(SyncWorker.started, started + 6);
  });
}
