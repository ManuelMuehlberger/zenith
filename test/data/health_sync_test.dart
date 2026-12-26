import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/data/health_memory.dart';
import 'package:zenith/data/real_stores.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/stores.dart';
import 'package:zenith/models/user_data.dart';
import 'package:zenith/services/health_bridge.dart';
import 'package:zenith/services/user_service.dart';

import '../helpers/test_database.dart';
import 'store_fixtures.dart';

/// A health app in memory, which behaves as the real ones do.
class _Phone implements HealthBridge {
  var available = true;
  HealthAccess allowed = (read: true, write: true);
  var broken = false;

  /// What happened, oldest first: a weight or the id of a deleted one.
  final _log = <Object>[];
  final written = <List<HealthWeight>>[];
  final tokens = <String?>[];
  var _next = 0;

  @override
  String get name => 'Apple Health';

  String scale(DateTime time, double kg, {String? id}) {
    final own = id ?? 'H${_next++}';
    _log.add((id: own, kg: kg, time: time, ownId: null));
    return own;
  }

  void delete(String id) => _log.add(id);

  /// Shows the first [count] entries no longer, without a word.
  void hide(int count) => _log.removeRange(0, count);

  /// The weights that are there now.
  Map<String, HealthWeight> get weights => {
    for (final entry in _log)
      if (entry case final HealthWeight weight)
        if (!_log.skip(_log.lastIndexOf(entry)).contains(weight.id))
          weight.ownId ?? weight.id: weight,
  };

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<HealthAccess> ask() async => access();

  @override
  Future<HealthAccess> access() async {
    if (broken) throw PlatformException(code: 'health');
    return allowed;
  }

  @override
  Future<HealthChanges> changes(String? token) async {
    tokens.add(token);
    final fresh = _log.skip(int.parse(token ?? '0')).toList();
    return (
      weights: [
        for (final entry in fresh)
          if (entry case final HealthWeight weight)
            if (!_log.skip(_log.lastIndexOf(entry)).contains(weight.id)) weight,
      ],
      gone: token == null ? const <String>[] : [...fresh.whereType<String>()],
      token: '${_log.length}',
      isAll: token == null,
    );
  }

  @override
  Future<void> write(List<HealthWeight> entries) async {
    written.add(entries);
    for (final entry in entries) {
      _log.add((
        id: 'H${_next++}',
        kg: entry.kg,
        time: entry.time,
        ownId: entry.ownId,
      ));
    }
  }

  @override
  Future<bool> openSettings() async => true;
}

void main() {
  useTestDatabase();
  late _Phone phone;
  setUp(() {
    phone = _Phone();
    // Kept from one test to the next, as the app has only one.
    UserService.instance.resetForTesting();
  });

  Future<RealStores> open() async {
    final stores = realStores(now: () => testTime, healthBridge: phone);
    addTearDown(stores.dispose);
    await stores.load();
    await pumpEventQueue();
    return stores;
  }

  Future<RealStores> openOn({bool withOlder = false}) async {
    testTime = DateTime(2026, 12, 22, 18);
    final stores = await open();
    await saveProfile(stores);
    expect(await stores.health!.turnOn(withOlder: withOlder), isTrue);
    await pumpEventQueue(times: 60);
    return stores;
  }

  Future<void> settle(RealStores stores) async {
    await stores.health!.sync();
    await pumpEventQueue(times: 60);
  }

  List<(DateTime, double)> shown(RealStores stores) => [
    for (final e in stores.insights.bodyWeight(Timeframe.all).entries)
      (e.date, e.kg),
  ];

  test('does nothing until it is switched on', () async {
    phone.scale(DateTime(2026, 12, 20, 7), 80);
    testTime = DateTime(2026, 12, 22, 18);
    final stores = await open();
    await saveProfile(stores);
    await stores.profile.saveBodyWeight(79);
    await settle(stores);

    expect((stores.health!.isAvailable, stores.health!.isOn), (true, false));
    expect(shown(stores), [(DateTime(2026, 12, 22), 79.0)]);
    expect(phone.written, isEmpty);
    expect(phone.tokens, isEmpty);
  });

  test('is not there on a phone without a health app', () async {
    phone.available = false;
    final stores = await open();

    expect(stores.health!.isAvailable, isFalse);
  });

  test('a weight of a scale shows up here, and changes with it', () async {
    final scale = phone.scale(DateTime(2026, 12, 20, 7), 80);
    phone.scale(DateTime(2026, 12, 21, 7), 80.5);
    final stores = await openOn();

    expect(shown(stores), [
      (DateTime(2026, 12, 20), 80.0),
      (DateTime(2026, 12, 21), 80.5),
    ]);
    expect(stores.health!.hasRead, isTrue);

    phone.scale(DateTime(2026, 12, 20, 7), 81, id: scale);
    await settle(stores);
    expect(shown(stores).first, (DateTime(2026, 12, 20), 81.0));

    phone.delete(scale);
    await settle(stores);
    expect(shown(stores), [(DateTime(2026, 12, 21), 80.5)]);
    // Nothing of another app is ever written.
    expect(phone.written, isEmpty);
  });

  test('a weight entered here shows up there once, also corrected', () async {
    final stores = await openOn();
    await stores.profile.saveBodyWeight(79);
    await pumpEventQueue(times: 60);
    expect(phone.weights.values.single.kg, 79);

    testTime = DateTime(2026, 12, 22, 19);
    await stores.profile.saveBodyWeight(78.5);
    await pumpEventQueue(times: 60);
    expect(phone.weights.values.single.kg, 78.5);

    // Read back, it is no second one.
    await settle(stores);
    await settle(stores);
    expect(shown(stores), [(DateTime(2026, 12, 22), 78.5)]);
    expect(await countRows('WeightEntry'), 1);
    expect(phone.written, hasLength(2));
  });

  test('a past weight changed here is changed there, and with Undo', () async {
    final stores = await openOn();
    await stores.profile.saveBodyWeight(79);
    await pumpEventQueue(times: 60);
    testTime = DateTime(2026, 12, 24, 8);

    final undo = await stores.profile.changeBodyWeight(
      DateTime(2026, 12, 22),
      77,
    );
    await pumpEventQueue(times: 60);
    final changed = phone.weights.values.single;
    expect(changed.kg, 77);

    await undo();
    await pumpEventQueue(times: 60);
    final back = phone.weights.values.single;
    expect(back.kg, 79);
    expect(back.time.isAfter(changed.time), isTrue);
    await settle(stores);
    expect(shown(stores), [(DateTime(2026, 12, 22), 79.0)]);
  });

  test('a weight from before that was sent is changed there too', () async {
    testTime = DateTime(2026, 12, 1, 8);
    final stores = await open();
    await saveProfile(stores);
    await stores.profile.saveBodyWeight(80);
    testTime = DateTime(2026, 12, 22, 18);
    await stores.health!.turnOn(withOlder: true);
    await pumpEventQueue(times: 60);
    expect(phone.weights.values.single.kg, 80);

    await stores.profile.changeBodyWeight(DateTime(2026, 12), 78);
    await pumpEventQueue(times: 60);

    expect(phone.weights.values.single.kg, 78);
  });

  test('what was deleted here does not come back from there', () async {
    phone.scale(DateTime(2026, 12, 20, 7), 80);
    var stores = await openOn();
    await stores.profile.saveBodyWeight(79);
    await pumpEventQueue(times: 60);

    await stores.profile.changeBodyWeight(DateTime(2026, 12, 20), null);
    final undo = await stores.profile.changeBodyWeight(
      DateTime(2026, 12, 22),
      null,
    );
    await settle(stores);
    expect(shown(stores), isEmpty);

    await undo();
    await settle(stores);
    expect(shown(stores), [(DateTime(2026, 12, 22), 79.0)]);

    // Neither after a restart that reads everything again.
    await stores.profile.changeBodyWeight(DateTime(2026, 12, 22), null);
    final memory = (await HealthMemory.read())!..token = null;
    await memory.save();
    UserService.instance.resetForTesting();
    stores = await open();
    await settle(stores);
    expect(shown(stores), isEmpty);
  });

  test('on a day with both, the one entered here counts', () async {
    final stores = await openOn();
    phone.scale(DateTime(2026, 12, 22, 21), 82);
    await stores.profile.saveBodyWeight(79);
    await settle(stores);

    expect(shown(stores), [(DateTime(2026, 12, 22), 79.0)]);
    expect(await countRows('WeightEntry'), 2);
    expect(phone.weights, hasLength(2));

    // The other one is not lost by entering one more.
    await stores.profile.saveBodyWeight(78);
    expect(await countRows('WeightEntry'), 2);
  });

  test('of several from a scale the last one of the day counts', () async {
    phone
      ..scale(DateTime(2026, 12, 20, 22), 81)
      ..scale(DateTime(2026, 12, 20, 7), 80);
    final stores = await openOn();

    expect(shown(stores), [(DateTime(2026, 12, 20), 81.0)]);
  });

  test('weights from before are written only when wanted', () async {
    testTime = DateTime(2026, 12, 10, 8);
    final first = await open();
    await saveProfile(first);
    await first.profile.saveBodyWeight(81);
    expect(first.health!.ownWeights, 1);

    final stores = await openOn();
    expect(phone.written, isEmpty);

    await stores.health!.turnOff();
    await stores.health!.turnOn(withOlder: true);
    await settle(stores);
    expect(phone.weights.values.single.time, DateTime(2026, 12, 10, 8));

    // Neither again nor twice.
    await stores.health!.turnOff();
    await stores.health!.turnOn(withOlder: true);
    await settle(stores);
    expect(phone.weights, hasLength(1));
    expect(shown(stores), [(DateTime(2026, 12, 10), 81.0)]);
  });

  test('switched off, what was read stays', () async {
    phone.scale(DateTime(2026, 12, 20, 7), 80);
    final stores = await openOn();
    await stores.health!.turnOff();
    phone.scale(DateTime(2026, 12, 21, 7), 70);
    await settle(stores);

    expect(shown(stores), [(DateTime(2026, 12, 20), 80.0)]);
    expect(await HealthMemory.read(), isNull);
  });

  test('goes on after a restart, and reads only what is new', () async {
    final only = phone.scale(DateTime(2026, 12, 19, 7), 79);
    await openOn();
    phone
      ..scale(DateTime(2026, 12, 20, 7), 80)
      ..delete(only);

    final stores = await open();
    await pumpEventQueue(times: 60);

    expect(stores.health!.isOn, isTrue);
    expect(shown(stores), [(DateTime(2026, 12, 20), 80.0)]);
    expect(phone.tokens, [null, '1']);
  });

  test('reads everything again after a restore', () async {
    final first = phone.scale(DateTime(2026, 12, 18, 7), 78);
    phone.scale(DateTime(2026, 12, 19, 7), 79);
    final deleted = phone.scale(DateTime(2026, 12, 20, 7), 80);
    final stores = await openOn();
    // The backup lacks the last weight and has one that is gone since.
    phone
      ..scale(DateTime(2026, 12, 21, 7), 81)
      ..delete(deleted);
    await settle(stores);
    await UserService.instance.keepHealthWeights(
      [
        WeightEntry.fromHealth(
          deleted,
          timestamp: DateTime(2026, 12, 20, 7),
          value: 80,
        ),
      ],
      gone: [WeightEntry.idFromHealth(first)],
    );

    await stores.load();
    await pumpEventQueue(times: 60);

    expect(phone.tokens.last, isNull);
    expect(shown(stores), [
      (DateTime(2026, 12, 18), 78.0),
      (DateTime(2026, 12, 19), 79.0),
      (DateTime(2026, 12, 21), 81.0),
    ]);
  });

  test('weights the phone only hides are not taken for deleted', () async {
    phone.scale(DateTime(2026, 10, 1, 7), 78);
    phone.scale(DateTime(2026, 12, 20, 7), 80);
    final stores = await openOn();
    // As a phone does that shows the last 30 days, or nothing at all.
    for (final hidden in [1, 1]) {
      phone.hide(hidden);
      await stores.load();
      await pumpEventQueue(times: 60);
      expect(phone.tokens.last, isNull);
      expect(shown(stores), hasLength(2));
    }
  });

  test('says what is not allowed and still does the rest', () async {
    phone.scale(DateTime(2026, 12, 20, 7), 80);
    phone.allowed = (read: false, write: true);
    final stores = await openOn();
    await stores.profile.saveBodyWeight(79);
    await pumpEventQueue(times: 60);
    expect(stores.health!.issue, HealthIssue.readRefused);
    expect(shown(stores), [(DateTime(2026, 12, 22), 79.0)]);
    expect(phone.weights, hasLength(2));

    phone.allowed = (read: null, write: false);
    await settle(stores);
    expect(stores.health!.issue, HealthIssue.writeRefused);
    expect(shown(stores), hasLength(2));

    phone.allowed = (read: false, write: false);
    await settle(stores);
    expect(stores.health!.issue, HealthIssue.refused);
    phone.allowed = (read: true, write: true);
    await settle(stores);
    expect(stores.health!.issue, isNull);
  });

  test('stays off when nothing is allowed', () async {
    phone.allowed = (read: false, write: false);
    testTime = DateTime(2026, 12, 22, 18);
    final stores = await open();
    await saveProfile(stores);

    expect(await stores.health!.turnOn(withOlder: false), isFalse);
    expect(stores.health!.isOn, isFalse);
    expect(stores.health!.issue, HealthIssue.refused);

    phone.broken = true;
    expect(await stores.health!.turnOn(withOlder: false), isFalse);
    expect(stores.health!.issue, HealthIssue.failed);
  });

  test('a weight that could not be sent goes the next time', () async {
    final stores = await openOn();
    phone.broken = true;
    await stores.profile.saveBodyWeight(79);
    await pumpEventQueue(times: 60);
    expect(stores.health!.issue, HealthIssue.failed);
    expect(phone.weights, isEmpty);

    phone.broken = false;
    await settle(stores);
    expect(phone.weights.values.single.kg, 79);
  });

  test('a weight that could not be stored comes again', () async {
    final stores = await openOn();
    phone.scale(DateTime(2026, 12, 20, 7), 80);
    await failWritesTo('WeightEntry');
    await settle(stores);
    expect(shown(stores), isEmpty);
    expect(stores.health!.issue, HealthIssue.failed);

    await dropTrigger('WeightEntry');
    await settle(stores);
    expect(shown(stores), [(DateTime(2026, 12, 20), 80.0)]);
  });

  test('leaves out what no person weighs, and made up weights', () async {
    phone
      ..scale(DateTime(2026, 12, 20, 7), 4)
      ..scale(DateTime(2026, 12, 21, 7), 301);
    testTime = DateTime(2026, 12, 22, 18);
    final stores = await open();
    await saveProfile(stores);
    await UserService.instance.keepHealthWeights([
      WeightEntry.madeUp(timestamp: DateTime(2026, 12), value: 80),
    ]);
    await stores.health!.turnOn(withOlder: true);
    await settle(stores);

    expect(shown(stores), [(DateTime(2026, 12), 80.0)]);
    expect(stores.health!.ownWeights, 0);
    expect(phone.written, isEmpty);
  });

  test('own weights come back after a new installation', () async {
    final before = await openOn();
    await before.profile.saveBodyWeight(79);
    await pumpEventQueue(times: 60);
    final id = phone.weights.keys.single;
    await emptyTable('WeightEntry');
    await HealthMemory.erase();
    UserService.instance.resetForTesting();

    final stores = await openOn();

    expect(shown(stores), [(DateTime(2026, 12, 22), 79.0)]);
    expect(stores.health!.hasRead, isFalse);
    expect(await countRows('WeightEntry', "id = '$id'"), 1);
  });

  /// Loads the app where the clock is [by] hours behind. The entries keep what
  /// their clock showed, so seen from them the moment of the switch moves.
  Future<void> fly(RealStores stores, {required int by}) async {
    final memory = (await HealthMemory.read())!;
    await HealthMemory(
      since: memory.since.subtract(Duration(hours: by)),
      older: memory.older,
      written: memory.written,
      seen: memory.seen,
      token: memory.token,
    ).save();
    await stores.load();
    await pumpEventQueue(times: 60);
  }

  test('a journey sends nothing again and nothing left out', () async {
    testTime = DateTime(2026, 12, 22, 16);
    final stores = await open();
    await saveProfile(stores);
    // Two hours before the sync is switched on, without this one.
    await stores.profile.saveBodyWeight(81);
    testTime = DateTime(2026, 12, 22, 18);
    await stores.health!.turnOn(withOlder: false);
    await settle(stores);
    await fly(stores, by: 6);
    expect(phone.written, isEmpty);

    // Corrected there, it is a new one.
    testTime = DateTime(2026, 12, 22, 19);
    await stores.profile.saveBodyWeight(80);
    await pumpEventQueue(times: 60);
    expect(phone.weights.values.single.kg, 80);

    await fly(stores, by: 3);
    await fly(stores, by: -9);
    expect(phone.written, hasLength(1));
  });

  test('weights of the phone before stay on a new one', () async {
    testTime = DateTime(2026, 12, 22, 18);
    final stores = await open();
    await saveProfile(stores);
    // From the backup. The new phone knows only two later weights.
    await UserService.instance.keepHealthWeights([
      for (final day in [1, 20])
        WeightEntry.fromHealth(
          'old$day',
          timestamp: DateTime(2026, 12, day, 7),
          value: 80,
        ),
    ]);
    phone.scale(DateTime(2026, 12, 10, 7), 79);
    final deleted = phone.scale(DateTime(2026, 12, 21, 7), 78);
    await stores.health!.turnOn(withOlder: false);
    await settle(stores);
    expect(shown(stores), hasLength(4));

    // What was read here is still followed.
    phone.delete(deleted);
    await stores.load();
    await pumpEventQueue(times: 60);
    expect(phone.tokens.last, isNull);
    expect(shown(stores), hasLength(3));
  });

  test('a phone without permission forgets what the last one read', () async {
    phone
      ..scale(DateTime(2026, 12, 10, 7), 79)
      ..scale(DateTime(2026, 12, 20, 7), 80);
    final stores = await openOn();
    // The system moved all of the app to a new phone, with other ids there.
    phone.allowed = (read: false, write: false);
    await settle(stores);
    expect((await HealthMemory.read())!.seen, isEmpty);

    phone
      ..hide(2)
      ..scale(DateTime(2026, 12, 9, 7), 81)
      ..allowed = (read: true, write: true);
    await stores.load();
    await pumpEventQueue(times: 60);
    expect(shown(stores), hasLength(3));
  });

  test('leaves out a weight from a clock that is far ahead', () async {
    phone
      ..scale(DateTime(2027, 6), 80)
      ..scale(DateTime(2026, 12, 23, 5), 79);
    final stores = await openOn();

    expect(shown(stores), [(DateTime(2026, 12, 23), 79.0)]);
  });

  test('an own weight that came back is not sent again', () async {
    final before = await openOn();
    await before.profile.saveBodyWeight(79);
    await pumpEventQueue(times: 60);
    await emptyTable('WeightEntry');
    await HealthMemory.erase();
    UserService.instance.resetForTesting();
    phone.written.clear();

    final stores = await openOn();
    await settle(stores);

    expect(shown(stores), hasLength(1));
    expect(phone.written, isEmpty);
  });

  test('switched off and on again, it goes on with what is there', () async {
    phone.scale(DateTime(2026, 12, 20, 7), 80);
    final stores = await openOn();
    await stores.profile.saveBodyWeight(79);
    await pumpEventQueue(times: 60);
    await stores.health!.turnOff();
    testTime = DateTime(2026, 12, 23, 8);
    await stores.profile.saveBodyWeight(78);
    phone.scale(DateTime(2026, 12, 21, 7), 77);

    await stores.health!.turnOn(withOlder: false);
    await settle(stores);
    expect(shown(stores).map((e) => e.$2), [80, 77, 79, 78]);
    // Entered while it was off, so it is one from before.
    expect(phone.weights, hasLength(3));
  });

  test('many calls at once read and write everything once', () async {
    final stores = await openOn();
    phone.scale(DateTime(2026, 12, 20, 7), 80);
    await Future.wait([
      stores.health!.sync(),
      stores.profile.saveBodyWeight(79),
      stores.health!.sync(),
      stores.profile.saveBodyWeight(78),
      stores.health!.sync(),
    ]);
    await pumpEventQueue(times: 80);

    expect(shown(stores).map((e) => e.$2), [80, 78]);
    expect(phone.weights, hasLength(2));
    expect(phone.weights.values.last.kg, 78);
  });
}
