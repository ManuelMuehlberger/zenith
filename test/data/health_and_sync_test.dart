import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zenith/data/real_stores.dart';
import 'package:zenith/services/database_helper.dart';
import 'package:zenith/services/sync/brake.dart';
import 'package:zenith/services/sync/sync_engine.dart';
import 'package:zenith/services/sync/sync_setup.dart';
import 'package:zenith/services/user_service.dart';

import '../helpers/test_database.dart';
import '../services/sync/faulty_place.dart';
import '../services/sync/sync_world.dart' show FakeIdentity;
import 'fake_health.dart';
import 'store_fixtures.dart';

/// Two phones that sync with each other and each with a health app. Only one of
/// them runs at a time, as the app has one database.
class _Phone {
  _Phone(this.name, this.health, this.world);

  final String name;
  final FakeHealth health;
  final _World world;
  final identity = FakeIdentity();
  Uint8List? _database;
  Map<String, Object> _preferences = {};

  SyncSurroundings around(RealStores stores) => SyncSurroundings(
    database: () => DatabaseHelper().database,
    identity: identity,
    seal: (_, _) async => null,
    now: () => testTime,
    newId: world.newId,
    phone: name,
    app: '1.0.0',
    isWorkoutRunning: () => false,
    mayShow: () => true,
    onShown: () async {
      await stores.loadAdded();
      await pumpEventQueue(times: 60);
    },
  );

  /// The app starts, reads the health app, does [act] and is closed.
  Future<void> use(Future<void> Function(RealStores stores) act) async {
    final path = await DatabaseHelper().databasePath;
    await DatabaseHelper().close();
    if (File(path).existsSync()) File(path).deleteSync();
    if (_database case final bytes?) File(path).writeAsBytesSync(bytes);
    SharedPreferences.setMockInitialValues(_preferences);
    UserService.instance.resetForTesting();
    testTime = testTime.add(const Duration(minutes: 5));
    final stores = realStores(now: () => testTime, healthBridge: health);
    await stores.load();
    await pumpEventQueue(times: 60);
    await act(stores);
    await pumpEventQueue(times: 60);
    stores.dispose();
    await DatabaseHelper().close();
    _database = File(path).readAsBytesSync();
    final stored = await SharedPreferences.getInstance();
    _preferences = {for (final key in stored.getKeys()) key: stored.get(key)!};
  }

  /// As the app does it when it is opened: both syncs.
  Future<void> open() => use((stores) async {
    await sync(stores);
    await stores.health!.sync();
  });

  Future<void> sync(RealStores stores) async {
    final engine = SyncEngine(world.place, around(stores));
    expect((await engine.run()).outcome, SyncOutcome.done);
    await pumpEventQueue(times: 60);
  }

  Future<List<(String, double)>> get weights async {
    late List<(String, double)> all;
    await use((stores) async {
      final db = await DatabaseHelper().database;
      all = [
        for (final row in await db.query('WeightEntry', orderBy: 'timestamp'))
          ('${row['timestamp']}'.substring(0, 10), row['value']! as double),
      ];
    });
    return all;
  }

  /// How often each weight was written into the health app by this phone.
  List<double> get written => [
    for (final entries in health.written)
      for (final entry in entries) entry.kg,
  ];
}

class _World {
  _World({required bool isShared}) {
    final health = FakeHealth();
    a = _Phone('a', health, this);
    b = _Phone(
      'b',
      isShared ? FakeHealth.sharedWith(health) : FakeHealth(),
      this,
    );
  }

  static final book = 'b' * 16;
  final place = FaultyPlace(Random(1));
  var _count = 0;
  String newId() => (_count++).toRadixString(36).padLeft(16, 'x');
  late final _Phone a;
  late final _Phone b;

  /// Both have the health app on, a has begun a sync and b has joined it.
  Future<void> begin({bool withOlder = false}) async {
    for (final phone in [a, b]) {
      await phone.use((stores) async {
        await saveProfile(stores);
        if (phone == a && withOlder) await stores.profile.saveBodyWeight(70);
      });
    }
    await a.use((stores) async {
      await stores.health!.turnOn(withOlder: withOlder);
      await pumpEventQueue(times: 60);
      await SyncEngine.begin(a.around(stores), book: book);
      await a.sync(stores);
    });
    await b.use((stores) async {
      await joinWith(b, stores);
      await stores.health!.turnOn(withOlder: withOlder);
    });
  }

  Future<void> joinWith(_Phone phone, RealStores stores) async {
    final setup = SyncSetup(place, phone.around(stores));
    var result = await setup.join(await setup.offer(book));
    if (result.question != null) {
      result = await setup.join(
        result.offer!,
        asked: result.question,
        answer: BrakeAnswer.delete,
      );
    }
    expect(result.outcome, JoinOutcome.done);
    await phone.sync(stores);
  }

  Future<void> settle() async {
    for (var i = 0; i < 3; i++) {
      await a.open();
      await b.open();
    }
  }
}

void main() {
  useTestDatabase();
  setUp(() => testTime = DateTime(2026, 12, 22, 18));

  for (final isShared in [true, false]) {
    group(isShared ? 'one health app for both' : 'a health app each', () {
      late _World world;
      late _Phone a;
      late _Phone b;
      setUp(() {
        world = _World(isShared: isShared);
        a = world.a;
        b = world.b;
      });

      test('a weight entered on one is written once', () async {
        await world.begin();
        await a.use((stores) async {
          await stores.profile.saveBodyWeight(80);
          await pumpEventQueue(times: 60);
          await a.sync(stores);
        });
        await world.settle();
        expect(await b.weights, [('2026-12-22', 80.0)]);
        expect(await a.weights, [('2026-12-22', 80.0)]);
        expect(a.written, [80.0]);
        expect(b.written, isEmpty);
      });

      test('one that the other phone changes is written by that one', () async {
        await world.begin();
        await a.use((stores) async {
          await stores.profile.saveBodyWeight(80);
          await a.sync(stores);
        });
        await b.open();
        await b.use((stores) async {
          await stores.profile.saveBodyWeight(81);
          await pumpEventQueue(times: 60);
          await b.sync(stores);
        });
        await world.settle();
        expect(await a.weights, [('2026-12-22', 81.0)]);
        expect(a.written, [80.0]);
        expect(b.written, [81.0]);
        // And back.
        await a.use((stores) async {
          await stores.profile.saveBodyWeight(82);
          await pumpEventQueue(times: 60);
          await a.sync(stores);
        });
        await world.settle();
        expect(await b.weights, [('2026-12-22', 82.0)]);
        expect(
          [a.written, b.written],
          [
            [80.0, 82.0],
            [81.0],
          ],
        );
      });

      test('older weights of the other are not written again', () async {
        await world.begin(withOlder: true);
        await world.settle();
        expect(a.written, [70.0]);
        expect(b.written, isEmpty);
        expect(await b.weights, [('2026-12-22', 70.0)]);
      });

      test('one deleted on a phone never comes back', () async {
        await world.begin();
        await a.use((stores) async {
          await stores.profile.saveBodyWeight(80);
          await a.sync(stores);
        });
        // Phone b has it in its own health app from earlier.
        if (!isShared) b.health.copyFrom(a.health);
        await world.settle();
        await a.use((stores) async {
          await stores.profile.changeBodyWeight(testTime, null);
          await a.sync(stores);
        });
        await world.settle();
        expect(await a.weights, isEmpty);
        expect(await b.weights, isEmpty);
        expect(
          [a.written, b.written],
          [
            [80.0],
            isEmpty,
          ],
        );
      });

      test('that of a scale is on both, and goes on both', () async {
        await world.begin();
        final id = a.health.scale(DateTime(2026, 12, 21, 7), 79);
        await world.settle();
        expect(await b.weights, [('2026-12-21', 79.0)]);
        expect(await a.weights, [('2026-12-21', 79.0)]);
        await b.use((stores) async {
          await stores.profile.changeBodyWeight(DateTime(2026, 12, 21), null);
          await b.sync(stores);
        });
        await world.settle();
        expect(await a.weights, isEmpty);
        expect(await b.weights, isEmpty);
        // It is not deleted in the health app, and still does not come back.
        expect(a.health.weights.keys, [id]);
        expect([a.written, b.written], [isEmpty, isEmpty]);
      });
    });
  }

  test('joining with weights writes none twice and brings none back', () async {
    final world = _World(isShared: false);
    final (a, b) = (world.a, world.b);
    // Both have weights of the same day, sent to their own health apps.
    for (final (phone, kg) in [(a, 80.0), (b, 90.0)]) {
      await phone.use((stores) async {
        await saveProfile(stores);
        await stores.health!.turnOn(withOlder: false);
        await stores.profile.saveBodyWeight(kg);
        await stores.profile.changeBodyWeight(
          DateTime(2026, 12, phone == a ? 10 : 11),
          kg,
        );
        await pumpEventQueue(times: 60);
      });
    }
    final written = (a.written.length, b.written.length);
    await a.use((stores) async {
      await SyncEngine.begin(a.around(stores), book: _World.book);
      await a.sync(stores);
    });
    await b.use((stores) => world.joinWith(b, stores));
    await world.settle();
    const all = [
      ('2026-12-10', 80.0),
      ('2026-12-11', 90.0),
      ('2026-12-22', 80.0),
    ];
    expect(await a.weights, all);
    expect(await b.weights, all);
    expect((a.written.length, b.written.length), written);
    // Only that of today was ever sent, as an own one.
    expect(b.health.weights.values.map((weight) => weight.kg), [90.0]);
  });

  test('a weight stays deleted after the sync was turned off', () async {
    final world = _World(isShared: true);
    final (a, b) = (world.a, world.b);
    await world.begin();
    await a.use((stores) async {
      await stores.profile.saveBodyWeight(80);
      await a.sync(stores);
    });
    await world.settle();
    await a.use((stores) async {
      await stores.profile.changeBodyWeight(testTime, null);
      await a.sync(stores);
    });
    await b.open();
    await b.use((stores) async {
      final db = await DatabaseHelper().database;
      for (final table in ['SyncPart', 'SyncShown', 'SyncFile', 'SyncLoss']) {
        await db.execute('DROP TABLE $table');
      }
      await db.execute('DROP TABLE SyncValue');
    });
    await b.use((stores) async => stores.health!.sync());
    expect(await b.weights, isEmpty);
  });
}
