import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/sync/differences.dart';
import 'package:zenith/services/sync/phone_parts.dart';

import '../merge/merge_fixtures.dart';

void main() {
  Differences between(Data phone, Data after) =>
      Differences.between(PhoneParts.of(phone.rows), PhoneParts.of(after.rows));

  Data all() => Data()
    ..exercise('custom-a', 'Sled')
    ..folder('f', 'Gym')
    ..plan('p', 'Push', folder: 'f')
    ..workout('w1')
    ..workout('w2')
    ..weight('k', DateTime(2026, 1, 2, 8), 80);

  test('the same on both sides is no difference, nor is what is new', () {
    expect(between(all(), all()).isEmpty, isTrue);
    final more = all()
      ..plan('q', 'Pull')
      ..workout('w3')
      ..weight('l', DateTime(2026, 1, 3), 81);
    expect(between(all(), more).isEmpty, isTrue);
    expect(between(more, all()).workouts, 0);
  });

  test('every kind is told, by its name on this phone', () {
    final phone = Data()
      ..exercise('custom-a', 'Rope')
      ..folder('f', 'Home')
      ..plan('p', 'Legs', folder: 'f')
      ..workout('w1', kg: 70)
      ..workout('w2', notes: 'hard')
      ..weight('k', DateTime(2026, 1, 2, 8), 79);
    final found = between(phone, all());
    expect(found.isEmpty, isFalse);
    expect((found.workouts, found.bodyWeights), (2, 1));
    expect(found.plans, ['Legs']);
    expect(found.exercises, ['Rope']);
    expect(found.folders, ['Home']);
    expect(found.hasOtherSettings, isFalse);
  });

  test('the goal, the rest and the gym are settings', () {
    expect(between(Data(restSeconds: 45), Data()).hasOtherSettings, isTrue);
    Data gym(String name) => Data()
      ..add('Gym', {
        'id': 'main',
        'name': name,
        'orderIndex': 0,
        'platesOffKg': '15',
        'platesOffLb': '',
        'dumbbellsKg': '',
        'dumbbellsLb': '',
        'highestLevel': 20,
      });
    expect(between(gym('Home'), gym('Work')).hasOtherSettings, isTrue);
    expect(between(gym('Home'), gym('Home')).isEmpty, isTrue);
  });

  test('a plan that came to both sides on its own can be the same one', () {
    final place = Data()..plan('q', 'push');
    expect(between(Data()..plan('p', 'Push'), place).plans, isEmpty);
    expect(between(Data()..plan('p', 'Push', kg: 80), place).plans, ['Push']);
  });

  test('the same folder under another id is no difference', () {
    final phone = Data()
      ..folder('f', 'Gym')
      ..plan('p', 'Push', folder: 'f');
    Data place(String folder) => Data()
      ..folder('g', folder)
      ..plan('p', 'Push', folder: 'g');
    expect(between(phone, place('gym')).plans, isEmpty);
    expect(between(phone, place('Home')).plans, ['Push']);
    expect(between(phone, Data()..plan('p', 'Push')).plans, ['Push']);
  });

  test('the same weight of a day under another id is no difference', () {
    final place = Data()..weight('l', DateTime(2026, 1, 2, 9), 80);
    final phone = Data()..weight('k', DateTime(2026, 1, 2, 8), 80);
    expect(between(phone, place).bodyWeights, 0);
  });
}
