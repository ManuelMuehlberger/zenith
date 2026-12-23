import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/constants/app_constants.dart';
import 'package:zenith/models/user_data.dart';
import 'package:zenith/services/insights/cache/insights_cache_store.dart';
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
    birthdate: DateTime(1990, 5, 4),
    units: units,
    weightHistory: weights,
    createdAt: DateTime(2026),
    theme: 'dark',
  );

  List<double> weights() => [
    for (final entry in service.currentProfile!.weightHistory) entry.value,
  ];

  test('a saved profile is loaded again with its sorted weights', () async {
    final profile = user(
      units: Units.imperial,
      weights: [weight(3, 81), weight(1, 80)],
    );
    expect(await service.isOnboardingComplete(), isFalse);

    await service.saveUserProfile(profile);
    service.resetForTesting();
    await service.loadUserProfile();

    final loaded = service.currentProfile!;
    expect((loaded.id, loaded.name), (profile.id, 'Test'));
    expect(loaded.birthdate, DateTime(1990, 5, 4));
    expect((loaded.units, loaded.theme), (Units.imperial, 'dark'));
    expect(weights(), [80, 81]);
    expect(await service.isOnboardingComplete(), isTrue);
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
    await expectLater(service.isOnboardingComplete(), throwsException);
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

  test('clearing removes the profile and every weight', () async {
    await service.saveUserProfile(user(weights: [weight(1, 80)]));

    await service.clearUserData();

    expect(service.currentProfile, isNull);
    expect(await countRows('UserData'), 0);
    expect(await countRows('WeightEntry'), 0);
  });

  test('a failed clear keeps the profile', () async {
    await service.saveUserProfile(user());
    await failWritesTo('UserData', operation: 'DELETE');

    await expectLater(service.clearUserData(), throwsException);

    expect(service.currentProfile, isNotNull);
  });

  test('changes discard the cached insight feed', () async {
    const cache = InsightsCacheStore(cacheKey: 'insight_feed_cache');
    final changes = <Future<void> Function()>[
      () => service.saveUserProfile(user()),
      () => service.recordWeightEntry(value: 80),
      service.clearUserData,
    ];
    for (final (index, change) in changes.indexed) {
      await cache.save(
        cache: {'entry': <String, dynamic>{}},
        lastUpdate: DateTime.now(),
      );
      await change();
      expect(await cache.load(), isNull, reason: 'change $index');
    }
  });

  test('weights are shown with one decimal and the unit', () async {
    expect(service.formatWeight(75.55), '75.55');

    await service.saveUserProfile(user());
    expect(service.formatWeight(75), '75.0 kg');

    await service.saveUserProfile(user(units: Units.imperial));
    expect(service.formatWeight(100), '220.5 lbs');
    expect(service.displayWeight(45.359237), 100);
    expect(service.storedWeight(100), 45.359237);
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

  test('reloading throws where loading keeps the old profile', () async {
    await service.saveUserProfile(user());
    await dropTable('WeightEntry');

    await service.loadUserProfile();
    await expectLater(service.reloadProfile(), throwsException);

    expect(service.currentProfile!.name, 'Test');
  });
}
