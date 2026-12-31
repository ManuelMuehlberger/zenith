import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/sync/book_lock.dart';
import 'package:zenith/services/sync/sync_jobs.dart';
import 'package:zenith/services/sync/sync_worker.dart';
import 'package:zenith/services/sync/unlock.dart';
import 'package:zenith/services/sync/webdav_place.dart';

import 'sync_phones.dart';
import 'sync_world.dart';
import 'worker_harness.dart';

/// The whole way is tested in auto_backup_setup_test.dart.
void main() {
  final lab = PhoneLab();
  setUp(lab.setUp);
  tearDown(lab.tearDown);

  test('only an address that can be used gives a place', () {
    expect(SyncJobs.webDav('http://cloud.example', 'sam', 'pass'), isNull);
    expect(
      SyncJobs.webDav('https://cloud.example', 'sam', 'pass')!(),
      isA<WebDavPlace>(),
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
