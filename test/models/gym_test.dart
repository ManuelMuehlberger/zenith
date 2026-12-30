import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/models/gym.dart';

void main() {
  test('plates and dumbbells are stored', () {
    final read = Gym.fromMap(
      Gym(
        platesOffKg: [25, 1.25],
        platesOffLb: [35],
        dumbbellsKg: [1, 2.5, 40, 28.5],
        dumbbellsLb: [5, 10, 120],
      ).toMap(),
    );

    expect(read.id, Gym.onlyId);
    expect(read.platesOffKg, [25, 1.25]);
    expect(read.platesOffLb, [35]);
    expect(read.dumbbellsKg, [1, 2.5, 40, 28.5]);
    expect(read.dumbbellsLb, [5, 10, 120]);
  });

  test('without settings 15 kg is off and the dumbbells are the usual', () {
    final gym = Gym();

    expect(gym.platesOffKg, [15]);
    expect(gym.platesOffLb, isEmpty);
    expect([...gym.dumbbellsKg, ...gym.dumbbellsLb], isEmpty);
    // Every size switched on stays so.
    expect(Gym.fromMap(Gym(platesOffKg: []).toMap()).platesOffKg, isEmpty);
    expect(() => gym.platesOffKg.add(5), throwsUnsupportedError);
  });

  test('the highest level is stored within 5 to 40', () {
    expect(Gym().highestLevel, 20);
    expect(Gym.fromMap(Gym(highestLevel: 32).toMap()).highestLevel, 32);
    Gym read(Object? level) =>
        Gym.fromMap({'id': Gym.onlyId, 'highestLevel': level});
    expect(read(null).highestLevel, 20);
    expect(read(2).highestLevel, 5);
    expect(read(99).highestLevel, 40);
  });
}
