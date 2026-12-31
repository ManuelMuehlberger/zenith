import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/auto_backup.dart';
import 'package:zenith/services/sync/book_lock.dart';
import 'package:zenith/services/sync/place.dart';
import 'package:zenith/services/sync/sync_jobs.dart';
import 'package:zenith/services/sync/sync_worker.dart';
import 'package:zenith/services/sync/unlock.dart';
import 'package:zenith/services/sync/worker_engine.dart';

import 'fake_folders.dart';
import 'sync_phones.dart';
import 'sync_world.dart';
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
