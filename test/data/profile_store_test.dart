import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/data/profile_store.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/models/user_data.dart';
import 'package:zenith/services/dao/user_dao.dart';
import 'package:zenith/services/user_service.dart';

import 'package:zenith/services/database_helper.dart';
import '../helpers/test_database.dart';
import 'store_fixtures.dart';

void main() {
  useTestDatabase();

  const profile = Profile(
    name: ' Alex ',
    figure: FigureShape.male,
    unit: WeightUnit.lb,
    weeklyGoal: 5,
    restSeconds: 90,
    vibrate: false,
    restSound: true,
  );

  test('there is no profile before the first one is saved', () async {
    final stores = await openStores();
    var told = 0;
    stores.profile.addListener(() => told++);
    expect(stores.profile.profile, isNull);

    await saveProfile(stores, profile: profile);

    expect(told, greaterThan(0));
    final loaded = (await restart()).profile.profile!;
    expect(
      (loaded.name, loaded.figure, loaded.unit),
      ('Alex', FigureShape.male, WeightUnit.lb),
    );
    expect(
      (loaded.weeklyGoal, loaded.restSeconds, loaded.vibrate),
      (5, 90, false),
    );
  });

  test('a first start begins with the gym that is stored', () async {
    await saveProfile(
      await openStores(),
      profile: profile.copyWith(highestLevel: 32, platesOffKg: [25]),
    );
    final db = await DatabaseHelper().database;
    await db.delete('UserData');
    final stores = await restart();

    expect(stores.profile.profile, isNull);
    final start = stores.profile.newProfile;
    expect((start.name, start.highestLevel), ('', 32));
    expect(start.platesOffKg, [25]);
    expect(start.restSeconds, 120);
  });

  test('saving keeps what the profile does not show', () async {
    await UserService.instance.saveUserProfile(
      UserData(
        name: 'Old',
        figure: 'male',
        units: UserService.instance.units,
        weightHistory: [WeightEntry(timestamp: DateTime(2026), value: 80)],
        createdAt: DateTime(2025),
      ),
    );
    final stores = await openStores();
    expect(stores.profile.profile!.figure, FigureShape.male);

    await stores.profile.save(stores.profile.profile!.copyWith(name: 'New'));

    final users = await UserDao().getAll();
    expect(users, hasLength(1));
    expect(users.single.createdAt, DateTime(2025));
    expect(users.single.figure, 'male');
    expect(await countRows('WeightEntry'), 1);
  });

  test('a second body weight of a day replaces the first', () async {
    final stores = await openStores();
    await saveProfile(stores);
    testTime = DateTime(2026, 3, 28, 23, 30);
    await stores.profile.saveBodyWeight(78);
    // The night of the change to summer time.
    testTime = DateTime(2026, 3, 29, 0, 30);
    await stores.profile.saveBodyWeight(79);
    testTime = DateTime(2026, 3, 29, 23, 30);
    await stores.profile.saveBodyWeight(80);

    expect(await countRows('WeightEntry'), 2);
    final report = stores.insights.bodyWeight(Timeframe.days7);
    expect([for (final e in report.entries) e.kg], [78, 80]);
    expect(report.entries.last.date, DateTime(2026, 3, 29));
  });

  test('of several entries of one day the last one counts', () async {
    final stores = await openStores();
    await saveProfile(stores);
    for (final (hour, kg) in [(20, 81.0), (8, 80.0)]) {
      await UserService.instance.recordWeightEntry(
        value: kg,
        timestamp: DateTime(2026, 12, 1, hour),
      );
    }

    expect(stores.insights.bodyWeight(Timeframe.days7).latestKg, 81);
    expect(stores.insights.bodyWeight(Timeframe.days7).entries, hasLength(1));
  });

  test('the own weight of a day counts before one of a scale', () async {
    final stores = await openStores();
    await saveProfile(stores);
    testTime = DateTime(2026, 12, 2, 8);
    await stores.profile.saveBodyWeight(80);
    final store = stores.profile as StoredProfileStore;
    WeightEntry read(String id, DateTime time, double kg) =>
        WeightEntry.fromHealth(id, timestamp: time, value: kg);

    await store.keepHealthWeights([
      read('A', DateTime(2026, 12, 2, 20), 85),
      read('B', DateTime(2026, 12, 1, 7), 81),
    ]);

    // The days are in order, wherever their weights came from.
    expect([for (final e in store.bodyWeights) e.kg], [81, 80]);
    expect([for (final e in store.ownWeights) e.value], [80]);
    await store.keepHealthWeights([], gone: [WeightEntry.idFromHealth('B')]);
    expect([for (final e in store.bodyWeights) e.kg], [80]);
  });

  test('a refused write leaves the profile and weight as before', () async {
    final stores = await openStores();
    await saveProfile(stores);
    await stores.profile.saveBodyWeight(78);
    await failWritesTo('UserData', operation: 'UPDATE');
    await failWritesTo('WeightEntry');

    await expectLater(
      saveProfile(stores, profile: const Profile(name: 'Sam')),
      throwsException,
    );
    await expectLater(stores.profile.saveBodyWeight(90), throwsException);

    expect(stores.profile.profile!.name, 'Alex');
    expect(stores.insights.bodyWeight(Timeframe.days7).latestKg, 78);
    expect(await countRows('WeightEntry', 'value = 78'), 1);
  });

  test('an unreadable profile is not replaced by a second one', () async {
    final stores = await openStores();
    await saveProfile(stores);
    UserService.instance.resetForTesting();
    await dropTable('WeightEntry');

    await expectLater(saveProfile(stores), throwsException);
    await expectLater(stores.load(), throwsException);

    expect(await countRows('UserData'), 1);
  });

  test('the settings of rest and plates are kept', () async {
    final stores = await openStores();
    await saveProfile(
      stores,
      profile: profile.copyWith(
        restTimer: false,
        plateColours: PlateColours.competition,
        platesOffKg: [25],
        platesOffLb: [35, 2.5],
        dumbbellsKg: [1, 2, 50, 28.5],
        dumbbellsLb: [5, 10, 120],
      ),
    );

    final loaded = (await restart()).profile.profile!;

    expect(
      (loaded.restTimer, loaded.plateColours),
      (false, PlateColours.competition),
    );
    expect(loaded.platesOffKg, [25.0]);
    expect(loaded.platesOffLb, [35.0, 2.5]);
    expect(loaded.dumbbellsKg, [1, 2, 50, 28.5]);
    expect(loaded.dumbbellsLb, [5, 10, 120]);
  });

  test('plates and dumbbells are stored with the gym', () async {
    final stores = await openStores();
    await saveProfile(
      stores,
      profile: profile.copyWith(platesOffKg: [25], dumbbellsLb: [5, 10, 120]),
    );

    final db = await DatabaseHelper().database;
    final gym = (await db.query('Gym')).single;
    expect(
      (gym['platesOffKg'], gym['dumbbellsLb']),
      ('25.0', '5.0,10.0,120.0'),
    );
    final user = (await db.query('UserData')).single;
    expect((user['platesOffKg'], user['dumbbellsLb']), ('15', ''));
  });

  group('a past day', () {
    final day = DateTime(2026, 12, 1);

    Future<StoredProfileStore> weighed() async {
      final stores = await openStores();
      await saveProfile(stores);
      for (final (date, kg) in [(1, 80.0), (2, 81.0)]) {
        testTime = DateTime(2026, 12, date, 8);
        await stores.profile.saveBodyWeight(kg);
      }
      return stores.profile as StoredProfileStore;
    }

    List<double> kgs(StoredProfileStore store) => [
      for (final entry in store.bodyWeights) entry.kg,
    ];

    test('gets another weight and its old one back', () async {
      final store = await weighed();
      final old = store.ownWeights.first;

      final undo = await store.changeBodyWeight(day, 79);
      final changed = store.ownWeights.first;
      expect(kgs(store), [79, 81]);
      expect(changed.id, old.id);
      expect(changed.timestamp.isAfter(old.timestamp), isTrue);

      await undo();
      expect(kgs(store), [80, 81]);
      // Later once more, as the health app takes nothing older.
      expect(
        store.ownWeights.first.timestamp.isAfter(changed.timestamp),
        isTrue,
      );
      expect(await countRows('WeightEntry'), 2);
    });

    test('is deleted and comes back as it was', () async {
      final store = await weighed();
      final old = store.ownWeights.first;
      final told = <String>[];
      store.onWeightsDeleted = (ids) async => told.addAll(ids);

      final undo = await store.changeBodyWeight(day, null);
      expect(kgs(store), [81]);
      expect(told, [old.id]);
      expect(await countRows('WeightEntry'), 1);

      await undo();
      expect(kgs(store), [80, 81]);
      expect(store.ownWeights.first.id, old.id);
      expect(store.ownWeights.first.timestamp, old.timestamp);
    });

    test('of a scale gets an own weight beside it', () async {
      final store = await weighed();
      final scale = WeightEntry.fromHealth(
        'A',
        timestamp: DateTime(2026, 11, 20, 7),
        value: 85,
      );
      await store.keepHealthWeights([scale]);

      final undo = await store.changeBodyWeight(DateTime(2026, 11, 20), 84);
      expect(kgs(store), [84, 80, 81]);
      expect(await countRows('WeightEntry'), 4);

      await undo();
      expect(kgs(store), [85, 80, 81]);
      expect(await countRows('WeightEntry'), 3);

      // Deleting takes all there is of the day.
      await store.changeBodyWeight(DateTime(2026, 11, 20), null);
      expect(kgs(store), [80, 81]);
    });

    test('stays as it was when the write is refused', () async {
      final store = await weighed();
      await failWritesTo('WeightEntry');

      await expectLater(store.changeBodyWeight(day, 79), throwsException);

      expect(kgs(store), [80, 81]);
    });
  });

  test('the highest level is stored with the gym', () async {
    final stores = await openStores();
    await saveProfile(stores, profile: profile.copyWith(highestLevel: 32));

    final db = await DatabaseHelper().database;
    expect((await db.query('Gym')).single['highestLevel'], 32);
    expect((await restart()).profile.profile!.highestLevel, 32);
  });
}
