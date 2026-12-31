import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/sync/brake.dart';
import 'package:zenith/services/sync/place.dart';
import 'package:zenith/services/sync/sync_engine.dart';
import 'package:zenith/services/sync/sync_worker.dart';
import 'package:zenith/services/sync/worker_engine.dart';

import 'random_edits.dart';
import 'sync_phones.dart';
import 'sync_world.dart';
import 'worker_harness.dart';

/// How many stories, and which is the first. By hand:
/// flutter test --dart-define=SEEDS=500 --dart-define=SEED=0 `<this file>`
const _seeds = int.fromEnvironment('SEEDS', defaultValue: 4);
const _first = int.fromEnvironment('SEED');

void main() {
  final lab = PhoneLab();
  late SyncWorld world;
  late Directory folder;

  setUp(() async {
    await lab.setUp();
    world = SyncWorld(lab, 1);
    folder = Directory('${lab.folder.path}/place')..createSync();
  });
  tearDown(lab.tearDown);

  WorkerEngine engineOf(SyncedPhone phone, {bool isApart = true}) =>
      WorkerEngine(workerOf(phone, isApart: isApart), folderPlace(folder));

  Future<void> expectEqual(SyncedPhone a, SyncedPhone b) async =>
      expectSameContent(await b.content, await a.content);

  for (final isApart in [true, false]) {
    test('two phones end the same, apart: $isApart', () async {
      final random = Random(5);
      final phones = [await world.phone('a'), await world.phone('b')];
      await setUpProfile(phones.first.phone);
      final engines = [
        for (final phone in phones) engineOf(phone, isApart: isApart),
      ];
      for (var i = 0; i < 12; i++) {
        final one = random.nextInt(2);
        for (var n = 0; n < 4; n++) {
          await phones[one].edit();
        }
        if (phones[one].isRunning) await phones[one].edit('finish');
        world.time = world.time.add(const Duration(hours: 1));
        await engines[one].run();
      }
      for (final engine in [...engines, ...engines]) {
        final report = await engine.run();
        if (report.question case final question?) {
          await engine.run(asked: question, answer: BrakeAnswer.delete);
        }
      }
      await expectEqual(phones.first, phones.last);
      final files = folder.listSync().length;
      for (final engine in engines) {
        expect((await engine.run()).outcome, SyncOutcome.done);
      }
      expect(folder.listSync(), hasLength(files));
    });
  }

  for (var seed = _first; seed < _first + _seeds; seed++) {
    test('ended at any moment while somebody writes, seed $seed', () async {
      final random = Random(seed);
      world = SyncWorld(lab, seed);
      final phones = [await world.phone('a'), await world.phone('b')];
      await setUpProfile(phones.first.phone);
      final marks = <String>[];
      Future<void> wait(int most) => Future<void>.delayed(
        Duration(microseconds: random.nextInt(most * 1000)),
      );
      for (var i = 0; i < 15; i++) {
        final phone = phones[random.nextInt(2)];
        final worker = workerOf(phone);
        final run = WorkerEngine(worker, folderPlace(folder)).run();
        for (var n = random.nextInt(4); n > 0; n--) {
          await wait(30);
          await phone.edit();
        }
        // It is on the phone once this is over, whatever the worker does.
        marks.add('mark${marks.length}');
        await phone.phone.db.insert('WeightEntry', {
          'id': marks.last,
          'userDataId': 'me',
          // A day has one weight, and the edits have their own.
          'timestamp': DateTime(2000, 1, marks.length).toIso8601String(),
          'value': 80.5,
        });
        if (random.nextBool()) {
          await wait(60);
          worker.abandon();
        }
        await run;
        if (phone.isRunning) await phone.edit('finish');
        world.time = world.time.add(const Duration(days: 1));
      }
      for (var i = 0; i < 3; i++) {
        for (final phone in phones) {
          final engine = engineOf(phone);
          final report = await engine.run();
          if (report.question case final question?) {
            await engine.run(asked: question, answer: BrakeAnswer.keep);
          }
        }
      }
      await expectEqual(phones.first, phones.last);
      for (final phone in phones) {
        final weights = await phone.phone.db.query('WeightEntry');
        expect([for (final row in weights) row['id']], containsAll(marks));
      }
      final files = folder.listSync().length;
      for (final phone in phones) {
        expect((await engineOf(phone).run()).outcome, SyncOutcome.done);
      }
      expect(folder.listSync(), hasLength(files));
    });
  }

  test('files are locked with the key that the phone gives out', () async {
    await world.protect('secret');
    final phone = await world.phone('a');
    await setUpProfile(phone.phone);
    final engine = engineOf(phone);
    expect((await engine.run()).outcome, SyncOutcome.done);
    final file = folder.listSync().whereType<File>().single;
    world.decode(file.uri.pathSegments.last, file.readAsBytesSync());

    phone.hasKey = false;
    expect((await engine.run()).outcome, SyncOutcome.locked);
    phone
      ..hasKey = true
      ..isShut = true;
    expect((await engine.run()).outcome, SyncOutcome.unfinished);
    expect((await engine.run(isByHand: true)).outcome, SyncOutcome.noSecrets);
  });

  test('says what the place said', () async {
    final phone = await world.phone('a');
    for (final problem in PlaceProblem.values) {
      final engine = WorkerEngine(workerOf(phone), brokenPlace(problem));
      await expectLater(
        engine.run(),
        throwsA(
          isA<PlaceError>().having((error) => error.problem, '', problem),
        ),
      );
    }
  });

  test('nothing runs during a workout, and none is held up', () async {
    final phone = await world.phone('a');
    await setUpProfile(phone.phone);
    phone.isRunning = true;
    expect((await engineOf(phone).run()).outcome, SyncOutcome.workout);
    phone.isRunning = false;

    final worker = workerOf(phone);
    var looks = 0;
    phone.onShown = null;
    final run = WorkerEngine(worker, folderPlace(folder)).run();
    // Until it is in the middle of its work.
    while (looks++ < 1000 && folder.listSync().isEmpty) {
      await Future<void>.delayed(const Duration(milliseconds: 1));
    }
    worker.abandon();
    await phone.phone.db.insert('Workout', {
      'id': 'mine',
      'name': 'Push',
      'status': 1,
    });
    expect((await run).outcome, isNot(SyncOutcome.asks));
    expect(
      await phone.phone.db.query('Workout', where: "id = 'mine'"),
      hasLength(1),
    );
    phone.isRunning = true;
    phone.isRunning = false;
    expect((await engineOf(phone).run()).outcome, SyncOutcome.done);
  });

  test('ends when it is closed, and never runs again', () async {
    final phone = await world.phone('a');
    final engine = engineOf(phone);
    final run = engine.run();
    await engine.close();
    expect(
      (await run).outcome,
      anyOf(SyncOutcome.off, SyncOutcome.done, SyncOutcome.unfinished),
    );
    final files = folder.listSync().length;
    expect((await engine.run()).outcome, SyncOutcome.unfinished);
    expect(folder.listSync(), hasLength(files));
  });

  test('two that ask at once get the same run', () async {
    final engine = engineOf(await world.phone('a'));
    final before = SyncWorker.started;
    final reports = await Future.wait([engine.run(), engine.run()]);
    expect(reports.first, same(reports.last));
    expect(SyncWorker.started, before + 1);
  });
}
