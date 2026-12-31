import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/backup_pictures.dart';
import 'package:zenith/services/database_helper.dart';
import 'package:zenith/services/sync/file_name.dart';
import 'package:zenith/services/sync/safety_copies.dart';
import 'package:zenith/services/sync/state_file.dart';
import 'package:zenith/services/sync/sync_engine.dart';
import 'package:zenith/services/sync/sync_store.dart';
import 'package:zenith/services/sync/sync_switch.dart';

import '../merge/merge_fixtures.dart';
import 'faulty_place.dart';
import 'synced_app.dart';

/// Turning the sync off, and taking a join back, with the real database files.
void main() {
  final app = SyncedApp();
  final harness = app.harness;
  setUp(app.setUp);
  tearDown(harness.tearDown);

  test('turning off leaves the data and the place alone', () async {
    await harness.phoneHas(app.own());
    expect(await app.switcher.status, SyncStatus.off);
    await app.join();
    expect(await app.switcher.status, SyncStatus.on);
    final before = await harness.dump();
    final files = {...app.place.files};
    app.place.calls.clear();
    await app.switcher.turnOff(app.engine);
    expect(app.store.values, isEmpty);
    final now = await harness.dump();
    for (final MapEntry(:key, :value) in before.entries) {
      if (key != SyncStore.values) expect(now[key], value, reason: key);
    }
    expect(await app.switcher.remembers, isTrue);
    expect(app.place.calls, isEmpty);
    expect(app.place.files, files);
    expect(await app.switcher.status, SyncStatus.off);
    expect((await app.engine.run()).outcome, SyncOutcome.off);
    // A new engine does not run either.
    app.engine = SyncEngine(app.place, app.around);
    expect((await app.engine.run()).outcome, SyncOutcome.off);
    expect(app.place.calls, isEmpty);
  });

  test('going back needs an engine, unless something may be lost', () async {
    await harness.phoneHas(app.own());
    await app.join();
    await expectLater(app.switcher.undoJoin(null), throwsA(isA<NotSent>()));
    expect(await app.switcher.status, SyncStatus.on);
    await app.switcher.undoJoin(null, mayLose: true);
    expect(await app.switcher.status, SyncStatus.off);
  });

  test('going back does not wait for what came to be shown', () async {
    await harness.phoneHas(app.own());
    await app.join();
    app
      ..mayShow = false
      ..otherSaves(
        Data(user: 'other')
          ..plan('q', 'Pull')
          ..workout('there')
          ..workout('later'),
        2,
      );
    await app.switcher.undoJoin(app.engine);
    expect(await app.workouts(), {'here', 'running'});
  });

  test('what the sync knows can be removed as well', () async {
    await harness.phoneHas(app.own());
    final before = await harness.dump();
    await app.join();
    await expectLater(app.switcher.forget(), throwsStateError);
    await app.switcher.turnOff(app.engine);
    await app.switcher.forget();
    expect((await harness.dump()).keys, before.keys);
    expect(await app.switcher.remembers, isFalse);
    expect(await app.switcher.status, SyncStatus.off);
    await app.switcher.forget();
  });

  test('turning on again changes nothing', () async {
    await harness.phoneHas(app.own());
    await app.join();
    final before = await harness.dump();
    final files = {...app.place.files};
    await app.switcher.turnOff(app.engine);
    final copies = await SafetyCopies(harness.files).list();
    await app.join();
    final now = await harness.dump();
    for (final MapEntry(:key, :value) in before.entries) {
      expect(now[key], value, reason: key);
    }
    expect(app.place.files, files);
    // Nothing had to be kept, as nothing changed.
    expect(await SafetyCopies(harness.files).list(), copies);
    expect((await app.engine.run()).isChanged, isFalse);
  });

  test('turning off stops a run that is going on', () async {
    await harness.phoneHas(app.own());
    await app.join();
    await harness.insertAll(await harness.database, {
      'WorkoutFolder': [
        {'id': 'g', 'name': 'Travel', 'orderIndex': 1},
      ],
    });
    var steps = 0;
    late Future<void> off;
    app.onStep = () async {
      if (steps++ == 2) off = app.switcher.turnOff(app.engine);
    };
    final files = app.place.files.length;
    expect((await app.engine.run()).outcome, SyncOutcome.off);
    await off;
    expect(app.place.files, hasLength(files));
    expect(await app.switcher.status, SyncStatus.off);
  });

  test('a phone with broken secrets can be turned off', () async {
    await harness.phoneHas(app.own());
    await app.join();
    app.store.isBroken = true;
    await app.switcher.turnOff(app.engine);
    expect(await app.switcher.status, SyncStatus.off);
  });

  group('taking a join back', () {
    test('gives exactly the old content', () async {
      await harness.phoneHas(app.own());
      final cover = File('${harness.documents}/exercise_pictures/cover_p.jpg')
        ..createSync(recursive: true);
      final since = File('${harness.documents}/exercise_pictures/cover_n.jpg')
        ..createSync();
      final before = await harness.dump();
      await app.join();
      await harness.insertAll(await harness.database, {
        'WorkoutFolder': [
          {'id': 'new', 'name': 'Travel', 'orderIndex': 1},
        ],
      });
      expect(await app.workouts(), {'here', 'running', 'there'});
      await app.switcher.undoJoin(app.engine);
      expect(await harness.dump(), before);
      expect(await app.switcher.status, SyncStatus.off);
      expect((cover.existsSync(), since.existsSync()), (true, true));
      expect(await BackupPictures.hasSetAside(harness.documents), isFalse);
      // What was made since is in the place.
      final last = [
        for (final name in app.place.files.keys)
          if (StateName.parse(name) != null) name,
      ].last;
      final parts = StateFile.decode(last, app.place.files[last]!).parts;
      expect(parts.keys, contains('folder/new'));
      expect((await app.engine.run()).outcome, SyncOutcome.off);
    });

    test('does not happen if something was not sent', () async {
      await harness.phoneHas(app.own());
      await app.join();
      await harness.insertAll(await harness.database, {
        'WorkoutFolder': [
          {'id': 'new', 'name': 'Travel', 'orderIndex': 1},
        ],
      });
      app.place.faultOf = (kind) => Fault.offline;
      await expectLater(
        app.switcher.undoJoin(app.engine),
        throwsA(isA<NotSent>()),
      );
      expect(await app.workouts(), contains('there'));
      expect(await app.switcher.status, SyncStatus.on);
      await app.switcher.undoJoin(app.engine, mayLose: true);
      expect(await app.workouts(), {'here', 'running'});
    });

    test('does not happen without a whole copy', () async {
      await harness.phoneHas(app.own());
      await app.join();
      final before = await harness.dump();
      final copy = File((await app.switcher.safetyCopy)!);
      final bytes = copy.readAsBytesSync();
      copy.writeAsBytesSync(Uint8List.sublistView(bytes, 0, 5000));
      await expectLater(
        app.switcher.undoJoin(app.engine, mayLose: true),
        throwsException,
      );
      expect((await harness.dump())['Workout'], before['Workout']);
      expect(await app.switcher.status, SyncStatus.on);
      copy.deleteSync();
      expect(await app.switcher.safetyCopy, isNull);
      await expectLater(
        app.switcher.undoJoin(app.engine),
        throwsA(isA<NoSafetyCopy>()),
      );
    });

    test('that is cut off at any step is done or never happened', () async {
      var isDone = false;
      for (var at = 0; !isDone; at++) {
        await harness.phoneHas(app.own());
        final old = await harness.dump();
        await app.join();
        final joined = await harness.dump();
        var step = 0;
        harness.onStep = () =>
            step++ == at ? throw const FileSystemException() : null;
        try {
          await app.switcher.undoJoin(app.engine, mayLose: true);
          isDone = true;
        } on FileSystemException {
          // As the next start does.
          harness.onStep = null;
          await DatabaseHelper().close();
          await harness.files.recover();
        }
        harness.onStep = null;
        final now = await harness.dump();
        expect(now, now.containsKey(SyncStore.values) ? joined : old);
        if (isDone) expect(now, old);
        await app.switcher.turnOff(app.engine);
        await app.switcher.forget();
        app.place.files.removeWhere((name, _) => !name.contains('a' * 16));
        for (final name in await SafetyCopies(harness.files).list()) {
          await SafetyCopies(harness.files).remove(name);
        }
        if (isDone) expect(at, greaterThan(3));
      }
    });

    test('is not offered to a phone that had nothing', () async {
      await harness.phoneHas(Data());
      await app.join();
      expect(await app.switcher.safetyCopy, isNull);
    });
  });

  test(
    'a restored backup leaves the phone without a sync, and says so',
    () async {
      await harness.phoneHas(app.own());
      await app.join();
      await harness.service.exportData();
      expect(await app.switcher.status, SyncStatus.on);
      expect(await harness.service.importData(), isTrue);
      expect(await app.switcher.status, SyncStatus.replaced);
      app.place.calls.clear();
      await app.switcher.turnOff(app.engine);
      expect(await app.switcher.status, SyncStatus.off);
      await app.join();
      expect(await app.workouts(), {'here', 'running', 'there'});
    },
  );
}
