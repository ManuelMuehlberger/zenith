import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/constants/app_constants.dart';
import 'package:zenith/models/user_data.dart';

void main() {
  group('WeightEntry', () {
    test('toMap and fromMap should be consistent', () {
      final entry = WeightEntry(timestamp: DateTime(2023, 1, 15), value: 75.5);

      final map = entry.toMap();
      final fromMap = WeightEntry.fromMap(map);

      expect(fromMap.timestamp, entry.timestamp);
      expect(fromMap.value, entry.value);
    });

    test('knows by its id where it came from', () {
      final time = DateTime(2023);
      final own = WeightEntry(timestamp: time, value: 80);
      final read = WeightEntry.fromHealth('A1', timestamp: time, value: 80);
      final madeUp = WeightEntry.madeUp(timestamp: time, value: 80);

      expect((own.isFromHealth, own.isMadeUp), (false, false));
      expect((read.isFromHealth, read.isMadeUp), (true, false));
      expect((madeUp.isFromHealth, madeUp.isMadeUp), (false, true));
      expect(read.id, WeightEntry.idFromHealth('A1'));
      expect(WeightEntry.fromMap(read.toMap()).isFromHealth, isTrue);
    });

    test('fromMap handles missing values', () {
      final map = <String, dynamic>{};
      final entry = WeightEntry.fromMap(map);

      expect(entry.value, 0.0);
    });
  });

  group('UserData', () {
    final testDate = DateTime(2023, 1, 15);
    final weightHistory = [
      WeightEntry(timestamp: testDate, value: 70.0),
      WeightEntry(
        timestamp: testDate.add(const Duration(days: 7)),
        value: 71.5,
      ),
    ];

    final userData = UserData(
      name: 'John Doe',
      units: Units.metric,
      weightHistory: weightHistory,
      createdAt: testDate,
    );
    test('toMap and fromMap should be consistent', () {
      final map = userData.toMap();
      final fromMap = UserData.fromMap(map);

      expect(fromMap.name, userData.name);
      expect(fromMap.units, userData.units);
      // Note: weightHistory is not preserved through toMap/fromMap as it's loaded separately
      expect(fromMap.weightHistory.length, 0);
      expect(fromMap.createdAt, userData.createdAt);
    });

    test('settings are kept by copyWith, toMap and fromMap', () {
      final changed = userData.copyWith(
        figure: 'female',
        weeklyGoal: 5,
        restSeconds: 90,
        vibrate: false,
        restSound: true,
      );

      final read = UserData.fromMap(changed.copyWith().toMap());

      expect(read.figure, 'female');
      expect(read.weeklyGoal, 5);
      expect(read.restSeconds, 90);
      expect(read.vibrate, isFalse);
      expect(read.restSound, isTrue);
    });

    test('a map without settings gets the defaults', () {
      final map = userData.toMap()
        ..remove('figure')
        ..remove('weeklyGoal')
        ..remove('restSeconds')
        ..remove('vibrate')
        ..remove('restSound');

      final read = UserData.fromMap(map);

      expect(read.figure, 'female');
      expect(read.weeklyGoal, 3);
      expect(read.restSeconds, 120);
      expect(read.vibrate, isTrue);
      expect(read.restSound, isFalse);
    });

    test('fromMap handles empty weightHistory', () {
      final map = {
        'name': 'Test',
        'units': 'metric',
        'weightHistory': [],
        'createdAt': '2023-01-15T00:00:00.000',
        'other_settings_json': '{}',
      };

      final userData = UserData.fromMap(map);
      expect(userData.weightHistory, isEmpty);
    });

    test('fromMap handles null weightHistory', () {
      final map = {
        'name': 'Test',
        'units': 'metric',
        'createdAt': '2023-01-15T00:00:00.000',
        'other_settings_json': '{}',
      };

      final userData = UserData.fromMap(map);
      expect(userData.weightHistory, isEmpty);
      expect(userData.name, 'Test');
      expect(userData.units, Units.metric);
    });

    test('copyWith creates new instance with updated values', () {
      final updated = userData.copyWith(
        name: 'Jane Doe',
        figure: 'male',
        units: Units.imperial,
      );

      expect(updated.name, 'Jane Doe');
      expect(updated.figure, 'male');
      expect(updated.units, Units.imperial);
      expect(updated.weightHistory, userData.weightHistory);
      expect(updated.createdAt, userData.createdAt);
    });

    test('constructor wraps weight history as immutable', () {
      expect(
        () => userData.weightHistory.add(
          WeightEntry(timestamp: DateTime(2023, 2, 1), value: 72.0),
        ),
        throwsUnsupportedError,
      );
    });
  });

  test('the settings of rest and plates are stored', () {
    final user =
        UserData(
          name: 'Alex',
          units: Units.metric,
          weightHistory: const [],
          createdAt: DateTime(2026),
        ).copyWith(
          restTimer: false,
          plateColours: 'iron',
          platesOffKg: [25, 1.25],
          platesOffLb: [35],
          dumbbellsKg: [1, 2.5, 40, 28.5],
          dumbbellsLb: [5, 10, 120],
        );

    final read = UserData.fromMap(user.copyWith().toMap());

    expect((read.restTimer, read.plateColours), (false, 'iron'));
    expect(read.platesOffKg, [25.0, 1.25]);
    expect(read.platesOffLb, [35.0]);
    expect(read.dumbbellsKg, [1, 2.5, 40, 28.5]);
    expect(read.dumbbellsLb, [5, 10, 120]);
    final old = UserData.fromMap({'name': 'Old'});
    expect((old.restTimer, old.plateColours), (true, 'zenith'));
    expect(old.platesOffKg, [15.0]);
    expect(old.platesOffLb, isEmpty);
    expect([...old.dumbbellsKg, ...old.dumbbellsLb], isEmpty);
    final created = UserData(
      name: 'New',
      units: user.units,
      weightHistory: const [],
      createdAt: DateTime(2026),
    );
    expect(created.platesOffKg, [15.0]);
    // Every size switched on stays so.
    final all = UserData.fromMap(created.copyWith(platesOffKg: []).toMap());
    expect(all.platesOffKg, isEmpty);
  });
}
