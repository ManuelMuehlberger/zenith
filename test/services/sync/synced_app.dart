import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/auto_backup.dart';
import 'package:zenith/data/exercise_pictures.dart';
import 'package:zenith/services/database_helper.dart';
import 'package:zenith/services/secret_store.dart';
import 'package:zenith/services/sync/file_name.dart';
import 'package:zenith/services/sync/state_file.dart';
import 'package:zenith/services/sync/sync_engine.dart';
import 'package:zenith/services/sync/sync_secrets.dart';
import 'package:zenith/services/sync/sync_setup.dart';
import 'package:zenith/services/sync/sync_switch.dart';

import '../merge/merge_fixtures.dart';
import '../merge/merge_harness.dart';
import 'faulty_place.dart';
import 'first_join_test.dart' show bookOf;

class FakeSecrets implements SecretStore {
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

/// One phone with the real files of the app and the real restore, and a place in
/// which another phone has saved a plan and the workout `there`.
class SyncedApp {
  final harness = MergeHarness();
  final book = 'b' * 16;
  final other = 'a' * 16;
  late FaultyPlace place;
  late FakeSecrets store;
  late SyncSecrets secrets;
  late SyncSwitch switcher;
  late SyncEngine engine;
  var time = DateTime.utc(2026, 6);
  var mayShow = true;
  var _count = 0;
  Future<void> Function()? onStep;

  SyncSurroundings get around => SyncSurroundings(
    database: () => DatabaseHelper().database,
    identity: secrets,
    seal: (_, _) async => null,
    now: () => time = time.add(const Duration(minutes: 1)),
    newId: () => (_count++).toRadixString(36).padLeft(16, 'x'),
    phone: 'Phone',
    app: '1.0.0',
    isWorkoutRunning: () => false,
    mayShow: () => mayShow,
    pictures: () async => ExercisePictures(documents: harness.documents),
    onStep: ({required isInTransaction}) async => await onStep?.call(),
  );

  Future<void> setUp() async {
    await harness.setUp();
    time = DateTime.utc(2026, 6);
    place = FaultyPlace(Random(1));
    store = FakeSecrets();
    secrets = SyncSecrets(store);
    switcher = SyncSwitch(around, secrets, goBackTo: harness.service.goBackTo);
    engine = SyncEngine(place, around);
    onStep = null;
    mayShow = true;
    otherSaves(
      Data(user: 'other')
        ..plan('q', 'Pull')
        ..workout('there'),
      1,
    );
  }

  /// The other phone saves [data] as what it has at [at].
  String otherSaves(Data data, int at) {
    final name = StateName.of(
      book: book,
      stamp: '${'$at'.padLeft(9, '0')}-0000-$other',
      random: 'r' * 16,
    ).text;
    place.files[name] = StateFile.encode(
      name,
      PhoneState(
        book: book,
        writer: other,
        phone: 'Other',
        app: '1.0.0',
        saved: time,
        parts: bookOf(data.rows, time: at),
      ),
    );
    return name;
  }

  Future<void> join({JoinWay way = JoinWay.together}) async {
    await secrets.keepLogin((
      place: BackupPlace.server,
      address: 'https://a.example',
      name: 'sam',
      password: 'pass',
    ));
    final setup = SyncSetup(place, around);
    if (await setup.remembers(book)) {
      await setup.goOn(book);
    } else {
      final result = await setup.join(await setup.offer(book), way: way);
      expect(result.outcome, JoinOutcome.done);
    }
    engine = SyncEngine(place, around);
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
}
