import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/backup_pictures.dart';
import 'package:zenith/services/database_helper.dart';
import 'package:zenith/services/secret_store.dart';
import 'package:zenith/services/sync/file_name.dart';
import 'package:zenith/services/sync/safety_copies.dart';
import 'package:zenith/services/sync/state_file.dart';
import 'package:zenith/services/sync/sync_engine.dart';
import 'package:zenith/services/sync/sync_secrets.dart';
import 'package:zenith/services/sync/sync_setup.dart';
import 'package:zenith/services/sync/sync_store.dart';
import 'package:zenith/services/sync/sync_switch.dart';

import '../merge/merge_fixtures.dart';
import '../merge/merge_harness.dart';
import 'faulty_place.dart';
import 'first_join_test.dart' show bookOf;

class _Secrets implements SecretStore {
  final values = <String, String>{};

  /// The phone cannot open what it kept.
  bool isBroken = false;

  @override
  Future<String?> read(String name) async =>
      isBroken ? throw const SecretsUnavailable() : values[name];
  @override
  Future<void> write(String name, String? value) async =>
      value == null ? values.remove(name) : values[name] = value;
  @override
  Future<void> clear() async => values.clear();
}

/// Turning the sync off, and taking a join back, with the real database files.
void main() {
  final harness = MergeHarness();
  final book = 'b' * 16;
  late FaultyPlace place;
  late _Secrets store;
  late SyncSecrets secrets;
  late SyncSwitch switcher;
  late SyncEngine engine;
  var time = DateTime.utc(2026, 6);
  var count = 0;
  Future<void> Function()? onStep;

  SyncSurroundings around() => SyncSurroundings(
    database: () => DatabaseHelper().database,
    identity: secrets,
    seal: (_, _) async => null,
    now: () => time = time.add(const Duration(minutes: 1)),
    newId: () => (count++).toRadixString(36).padLeft(16, 'x'),
    phone: 'Phone',
    app: '1.0.0',
    isWorkoutRunning: () => false,
    mayShow: () => true,
    onStep: ({required isInTransaction}) async => await onStep?.call(),
  );

  setUp(() async {
    await harness.setUp();
    place = FaultyPlace(Random(1));
    store = _Secrets();
    secrets = SyncSecrets(store);
    switcher = SyncSwitch(
      around(),
      secrets,
      goBackTo: harness.service.goBackTo,
    );
    engine = SyncEngine(place, around());
    onStep = null;
    final other = Data(user: 'other')
      ..plan('q', 'Pull')
      ..workout('there');
    final name = StateName.of(
      book: book,
      stamp: '000000001-0000-${'a' * 16}',
      random: 'r' * 16,
    );
    place.files[name.text] = StateFile.encode(
      name.text,
      PhoneState(
        book: book,
        writer: name.writer,
        phone: 'Other',
        app: '1.0.0',
        saved: time,
        parts: bookOf(other.rows),
      ),
    );
  });
  tearDown(harness.tearDown);

  Future<void> join() async {
    await secrets.keepLogin('sam', 'pass');
    final setup = SyncSetup(place, around());
    final result = await setup.join(await setup.offer(book));
    expect(result.outcome, JoinOutcome.done);
    engine = SyncEngine(place, around());
    expect((await engine.run()).outcome, SyncOutcome.done);
  }

  Data own() => Data()
    ..folder('f', 'Gym')
    ..plan('p', 'Push', folder: 'f', cover: 'cover_p.jpg')
    ..workout('here', plan: 'p')
    ..workout('running', status: 1)
    ..weight('k', DateTime(2026, 1, 2), 80);

  Future<Set<Object?>> workouts() async => {
    for (final row in await harness.rows('Workout')) row['id'],
  };

  test('turning off leaves the data and the place alone', () async {
    await harness.phoneHas(own());
    expect(await switcher.status, SyncStatus.off);
    await join();
    expect(await switcher.status, SyncStatus.on);
    final before = await harness.dump();
    final files = {...place.files};
    place.calls.clear();
    await switcher.turnOff(engine);
    expect(store.values, isEmpty);
    expect(await harness.dump(), {
      for (final MapEntry(:key, :value) in before.entries)
        if (!SyncStore.tables.contains(key)) key: value,
    });
    expect(place.calls, isEmpty);
    expect(place.files, files);
    expect(await switcher.status, SyncStatus.off);
    expect((await engine.run()).outcome, SyncOutcome.off);
  });

  test('turning on again changes nothing', () async {
    await harness.phoneHas(own());
    await join();
    await switcher.turnOff(engine);
    final before = await harness.dump();
    final copies = await SafetyCopies(harness.files).list();
    await join();
    final now = await harness.dump();
    for (final MapEntry(:key, :value) in before.entries) {
      expect(now[key], value, reason: key);
    }
    // Nothing had to be kept, as nothing changed.
    expect(await SafetyCopies(harness.files).list(), copies);
    expect((await engine.run()).isChanged, isFalse);
  });

  test('turning off stops a run that is going on', () async {
    await harness.phoneHas(own());
    await join();
    await harness.insertAll(await harness.database, {
      'WorkoutFolder': [
        {'id': 'g', 'name': 'Travel', 'orderIndex': 1},
      ],
    });
    var steps = 0;
    late Future<void> off;
    onStep = () async {
      if (steps++ == 2) off = switcher.turnOff(engine);
    };
    final files = place.files.length;
    expect((await engine.run()).outcome, SyncOutcome.off);
    await off;
    expect(place.files, hasLength(files));
    expect(await SyncStore.exists(await harness.database), isFalse);
  });

  test('a phone with broken secrets can be turned off', () async {
    await harness.phoneHas(own());
    await join();
    store.isBroken = true;
    await switcher.turnOff(engine);
    expect(await SyncStore.exists(await harness.database), isFalse);
  });

  group('taking a join back', () {
    test('gives exactly the old content', () async {
      await harness.phoneHas(own());
      final cover = File('${harness.documents}/exercise_pictures/cover_p.jpg')
        ..createSync(recursive: true);
      final since = File('${harness.documents}/exercise_pictures/cover_n.jpg')
        ..createSync();
      final before = await harness.dump();
      await join();
      await harness.insertAll(await harness.database, {
        'WorkoutFolder': [
          {'id': 'new', 'name': 'Travel', 'orderIndex': 1},
        ],
      });
      expect(await workouts(), {'here', 'running', 'there'});
      await switcher.undoJoin(engine);
      expect(await harness.dump(), before);
      expect(await switcher.status, SyncStatus.off);
      expect((cover.existsSync(), since.existsSync()), (true, true));
      expect(await BackupPictures.hasSetAside(harness.documents), isFalse);
      // What was made since is in the place.
      final last = [
        for (final name in place.files.keys)
          if (StateName.parse(name) != null) name,
      ].last;
      final parts = StateFile.decode(last, place.files[last]!).parts;
      expect(parts.keys, contains('folder/new'));
      expect((await engine.run()).outcome, SyncOutcome.off);
    });

    test('does not happen if something was not sent', () async {
      await harness.phoneHas(own());
      await join();
      await harness.insertAll(await harness.database, {
        'WorkoutFolder': [
          {'id': 'new', 'name': 'Travel', 'orderIndex': 1},
        ],
      });
      place.faultOf = (kind) => Fault.offline;
      await expectLater(switcher.undoJoin(engine), throwsA(isA<NotSent>()));
      expect(await workouts(), contains('there'));
      expect(await switcher.status, SyncStatus.on);
      await switcher.undoJoin(engine, mayLose: true);
      expect(await workouts(), {'here', 'running'});
    });

    test('does not happen without a whole copy', () async {
      await harness.phoneHas(own());
      await join();
      final before = await harness.dump();
      final copy = File((await switcher.safetyCopy)!);
      final bytes = copy.readAsBytesSync();
      copy.writeAsBytesSync(Uint8List.sublistView(bytes, 0, 5000));
      await expectLater(
        switcher.undoJoin(engine, mayLose: true),
        throwsException,
      );
      expect((await harness.dump())['Workout'], before['Workout']);
      expect(await switcher.status, SyncStatus.on);
      copy.deleteSync();
      expect(await switcher.safetyCopy, isNull);
      await expectLater(
        switcher.undoJoin(engine),
        throwsA(isA<NoSafetyCopy>()),
      );
    });

    test('that is cut off at any step is done or never happened', () async {
      var isDone = false;
      for (var at = 0; !isDone; at++) {
        await harness.phoneHas(own());
        final old = await harness.dump();
        await join();
        final joined = await harness.dump();
        var step = 0;
        harness.onStep = () =>
            step++ == at ? throw const FileSystemException() : null;
        try {
          await switcher.undoJoin(engine, mayLose: true);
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
        await switcher.turnOff(engine);
        place.files.removeWhere((name, _) => !name.contains('a' * 16));
        for (final name in await SafetyCopies(harness.files).list()) {
          await SafetyCopies(harness.files).remove(name);
        }
        if (isDone) expect(at, greaterThan(3));
      }
    });

    test('is not offered to a phone that had nothing', () async {
      await harness.phoneHas(Data());
      await join();
      expect(await switcher.safetyCopy, isNull);
    });
  });

  test(
    'a restored backup leaves the phone without a sync, and says so',
    () async {
      await harness.phoneHas(own());
      await join();
      await harness.service.exportData();
      expect(await switcher.status, SyncStatus.on);
      expect(await harness.service.importData(), isTrue);
      expect(await switcher.status, SyncStatus.replaced);
      place.calls.clear();
      await switcher.turnOff(engine);
      expect(await switcher.status, SyncStatus.off);
      await join();
      expect(await workouts(), {'here', 'running', 'there'});
    },
  );
}
