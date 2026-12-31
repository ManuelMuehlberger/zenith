import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';
import 'package:zenith/services/sync/sync_worker.dart';
import 'package:zenith/services/sync/worker_database.dart';

import 'fake_folders.dart';
import 'fake_sign_in.dart';
import 'google_server.dart';
import 'sync_phones.dart';
import 'sync_world.dart';
import 'worker_harness.dart';

// What is sent to an isolate may hold nothing of a test, so all of it is here.

Future<int> _count(WorkerTools tools) async => Isolates.count = 5;

Future<void> _throw(WorkerTools tools) async => throw const FormatException();

Future<void> _throwLater(WorkerTools tools) {
  Timer.run(() => throw StateError('nobody waits for it'));
  return Completer<void>().future;
}

Future<void> _log(WorkerTools tools) async =>
    Logger('Worker').warning('from the worker');

Future<void> _addAndWait(WorkerTools tools) async {
  final db = await tools.around.database();
  await db.transaction((txn) async {
    await txn.insert('Gym', {'id': 'half', 'name': 'Half'});
    await tools.secrets.keep('waits');
    await Completer<void>().future;
  });
}

Future<void> _addAndBreak(WorkerTools tools) async {
  final db = await tools.around.database();
  await db.transaction((txn) async {
    await txn.insert('Gym', {'id': 'half', 'name': 'Half'});
    await _throwLater(tools);
  });
}

Future<(bool, bool)> _look(WorkerTools tools) async {
  final before = tools.around.mayShow();
  await tools.around.onShown!();
  await tools.around.onStep!(isInTransaction: false);
  return (before, tools.around.mayShow());
}

Future<List<String>> _useFolder(WorkerTools tools) async {
  const bookmark = 'bookmark 1';
  final folder = await Directory.systemTemp.createTemp('worker');
  final path = '${folder.path}/file';
  await File(path).writeAsBytes([1]);
  await tools.folders.write(bookmark, 'a.zen', path);
  final listing = await tools.folders.list(bookmark);
  await tools.folders.read(bookmark, 'a.zen', path);
  await tools.folders.delete(bookmark, 'a.zen');
  await folder.delete(recursive: true);
  return [for (final file in listing.files) file.name];
}

Future<void> _pick(WorkerTools tools) => tools.folders.pick();

Future<String> _askGoogle(WorkerTools tools) async {
  final first = await tools.google.token('files', 'sam@a.example');
  return tools.google.token('files', 'sam@a.example', refused: first);
}

Future<void> _signIn(WorkerTools tools) => tools.google.ask('files');

/// Each isolate has its own.
abstract final class Isolates {
  static var count = 0;
}

void main() {
  final lab = PhoneLab();
  late SyncedPhone phone;
  setUp(() async {
    await lab.setUp();
    phone = await SyncWorld(lab, 1).phone('a');
  });
  tearDown(lab.tearDown);

  Future<void> until(bool Function() isSo) async {
    while (!isSo()) {
      await Future<void>.delayed(const Duration(milliseconds: 1));
    }
  }

  test('work is done elsewhere, and what it says comes back', () async {
    final worker = workerOf(phone);
    expect(await worker.run(_count), 5);
    expect(Isolates.count, 0);
    await expectLater(worker.run(_throw), throwsFormatException);
    final log = <String>[];
    final heard = Logger.root.onRecord.listen((note) => log.add(note.message));
    addTearDown(heard.cancel);
    await worker.run(_log);
    expect(log, ['from the worker']);
  });

  test('the folders of the phone stay with the app', () async {
    final cloud = Directory('${lab.folder.path}/cloud')..createSync();
    final folders = FakeFolders(cloud);
    final phone = await SyncWorld(lab, 1).phone('a');
    final worker = workerOf(phone, folders: folders);
    expect(await worker.run(_useFolder), ['a.zen']);
    expect(folders.calls, [
      'write a.zen',
      'list',
      'read a.zen',
      'delete a.zen',
    ]);
    await expectLater(worker.run(_pick), throwsUnsupportedError);
  });

  test('the accounts of the phone stay with the app', () async {
    final google = FakeGoogle(GoogleServer());
    final worker = workerOf(phone, google: google);
    expect(await worker.run(_askGoogle), google.server.access);
    expect(google.calls, [
      'token sam@a.example first',
      'token sam@a.example other',
    ]);
    await expectLater(worker.run(_signIn), throwsUnsupportedError);
  });

  test('one that breaks ends the work, and the next one runs', () async {
    final worker = workerOf(phone);
    await expectLater(worker.run(_throwLater), throwsA(isA<Abandoned>()));
    expect(await worker.run(_count), 5);
  });

  test('one that breaks leaves no transaction open', () async {
    await expectLater(
      workerOf(phone).run(_addAndBreak),
      throwsA(isA<Abandoned>()),
    );
    await phone.phone.db
        .insert('Gym', {'id': 'mine', 'name': 'Mine'})
        .timeout(const Duration(seconds: 5));
    expect(await phone.phone.db.query('Gym', where: "id = 'half'"), isEmpty);
  });

  test('abandoned work is taken back and holds up nobody', () async {
    final worker = workerOf(phone);
    final work = worker.run(_addAndWait);
    unawaited(work.then((_) {}, onError: (_) {}));
    await until(() => phone.identity.writer == 'waits');
    worker.abandon();
    await phone.phone.db.insert('Gym', {'id': 'mine', 'name': 'Mine'});
    await expectLater(work, throwsA(isA<Abandoned>()));
    final gyms = await phone.phone.db.query('Gym', where: "id != 'default'");
    final names = [for (final gym in gyms) gym['id']];
    expect(names, contains('mine'));
    expect(names, isNot(contains('half')));
    expect(await worker.run(_count), 5, reason: 'it can be used again');
    await worker.close();
    await expectLater(worker.run(_count), throwsA(isA<Abandoned>()));
  });

  test('a page that opens meanwhile is seen at the next step', () async {
    phone
      ..mayShow = true
      ..onShown = () async => phone.mayShow = false;
    expect(await workerOf(phone).run(_look), (true, false));
  });
}
