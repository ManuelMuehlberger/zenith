import 'package:zenith/models/gym.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/constants/app_constants.dart';
import 'package:zenith/models/user_data.dart';
import 'package:zenith/services/user_service.dart';

import '../helpers/test_database.dart';

void main() {
  useTestDatabase();

  final service = UserService.instance;

  setUp(service.resetForTesting);

  WeightEntry weight(int day, double value) =>
      WeightEntry(timestamp: DateTime(2026, 6, day), value: value);

  UserData user({
    String name = 'Test',
    Units units = Units.metric,
    List<WeightEntry> weights = const [],
  }) => UserData(
    name: name,
    units: units,
    weightHistory: weights,
    createdAt: DateTime(2026),
  );

  List<double> weights() => [
    for (final entry in service.currentProfile!.weightHistory) entry.value,
  ];

  test('a saved profile is loaded again with its sorted weights', () async {
    final profile = user(
      units: Units.imperial,
      weights: [weight(3, 81), weight(1, 80)],
    );

    await service.saveUserProfile(profile);
    service.resetForTesting();
    await service.loadUserProfile();

    final loaded = service.currentProfile!;
    expect((loaded.id, loaded.name), (profile.id, 'Test'));
    expect((loaded.units, loaded.createdAt), (Units.imperial, DateTime(2026)));
    expect(weights(), [80, 81]);
  });

  test('saving again updates the profile and its weights', () async {
    final entry = weight(1, 80);
    final profile = user(weights: [entry]);
    await service.saveUserProfile(profile);

    await service.saveUserProfile(
      profile.copyWith(
        name: 'New',
        weightHistory: [
          WeightEntry(id: entry.id, timestamp: entry.timestamp, value: 79),
        ],
      ),
    );

    expect(service.currentProfile!.name, 'New');
    expect(weights(), [79]);
    expect(await countRows('UserData'), 1);
  });

  test('saving an old copy does not lose newer weights', () async {
    final profile = user(weights: [weight(1, 80)]);
    await service.saveUserProfile(profile);
    await service.recordWeightEntry(value: 81, timestamp: DateTime(2026, 6, 2));

    await service.saveUserProfile(profile.copyWith(name: 'New'));

    expect(weights(), [80, 81]);
  });

  test('a failed save stores nothing', () async {
    await failWritesTo('WeightEntry');

    await expectLater(
      service.saveUserProfile(user(weights: [weight(1, 80)])),
      throwsException,
    );

    expect(service.currentProfile, isNull);
    expect(await countRows('UserData'), 0);
  });

  test('a name is required', () async {
    for (final name in ['', '   ']) {
      await expectLater(
        service.saveUserProfile(user(name: name)),
        throwsArgumentError,
      );
    }
    expect(await countRows('UserData'), 0);
  });

  test('an unreadable database is not mistaken for a new user', () async {
    await service.saveUserProfile(user());
    await dropTable('UserData');

    await service.loadUserProfile();

    expect(service.currentProfile!.name, 'Test');
    await expectLater(service.reloadProfile(), throwsException);
  });

  test('recorded weights are stored in order of time', () async {
    await service.saveUserProfile(user(weights: [weight(3, 82)]));

    await service.recordWeightEntry(value: 81, timestamp: DateTime(2026, 6, 2));
    expect(weights(), [81, 82]);
    await service.loadUserProfile();
    expect(weights(), [81, 82]);

    service.resetForTesting();
    await expectLater(service.recordWeightEntry(value: 1), throwsStateError);
  });

  test('the weight of a day replaces the one stored for it', () async {
    await expectLater(
      service.saveDailyWeight(80, DateTime(2026, 6, 1)),
      throwsStateError,
    );
    await service.saveUserProfile(user(weights: [weight(1, 80)]));

    await service.saveDailyWeight(81, DateTime(2026, 6, 1, 20));
    await service.saveDailyWeight(82, DateTime(2026, 6, 2));

    expect(weights(), [81, 82]);
    expect(await countRows('WeightEntry'), 2);
  });

  test('a day is put as given, which needs a profile and is told', () async {
    await expectLater(
      service.putWeightsOfDay(DateTime(2026, 6, 1), const []),
      throwsStateError,
    );
    await service.saveUserProfile(
      user(weights: [weight(1, 80), weight(2, 81)]),
    );
    var told = 0;
    void listener() => told++;
    service.addListener(listener);

    await service.putWeightsOfDay(DateTime(2026, 6, 1), const []);

    service.removeListener(listener);
    expect(weights(), [81]);
    expect(told, 1);
  });

  test('weights of the health app need a profile and are told', () async {
    final entry = WeightEntry.fromHealth(
      'A',
      timestamp: DateTime(2026, 6, 2),
      value: 82,
    );
    await expectLater(service.keepHealthWeights([entry]), throwsStateError);

    await service.saveUserProfile(user(weights: [weight(1, 80)]));
    var told = 0;
    void tell() => told++;
    service.addListener(tell);
    addTearDown(() => service.removeListener(tell));
    await service.keepHealthWeights([entry]);
    expect(weights(), [80.0, 82.0]);
    expect(told, 1);
    await service.keepHealthWeights([], gone: [entry.id]);
    expect(weights(), [80.0]);
  });

  test('reloading throws where loading keeps the old profile', () async {
    await service.saveUserProfile(user());
    await dropTable('WeightEntry');

    await service.loadUserProfile();
    await expectLater(service.reloadProfile(), throwsException);

    expect(service.currentProfile!.name, 'Test');
  });

  test('the gym is saved and loaded with the profile', () async {
    await service.saveUserProfile(user(), gym: Gym(platesOffKg: [20]));
    expect(service.currentGym.platesOffKg, [20]);
    // A save that names no gym leaves it.
    await service.saveUserProfile(user());
    expect(service.currentGym.platesOffKg, [20]);

    service.resetForTesting();
    expect(service.currentGym.platesOffKg, [15]);
    await service.reloadProfile();
    expect(service.currentGym.platesOffKg, [20]);
  });
}
