import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/dumbbells.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/domain/weight_step.dart';

void main() {
  const kg = WeightUnit.kg;
  final usual = Dumbbells.usual(kg);

  test('the usual sizes', () {
    expect(usual.sizes(kg), [
      for (var i = 1.0; i <= 10; i++) i,
      for (var i = 12.0; i <= 50; i += 2) i,
    ]);
    final lb = Dumbbells.usual(WeightUnit.lb).sizes(WeightUnit.lb);
    expect(lb.take(3), [2.5, 5, 7.5]);
    expect(lb.skip(9).take(3), [25, 30, 35]);
    expect(lb.last, 100);
  });

  test('odd sizes stand among the others, once', () {
    final gym = usual.withOwn(28.5).withOwn(17).withOwn(28.5);

    expect(gym.own, [17, 28.5]);
    expect(gym.sizes(kg), containsAllInOrder([16, 17, 18, 28, 28.5, 30]));
    expect(gym.withoutOwn(17).own, [28.5]);
    // One that the steps have anyway is not there twice.
    final sizes = usual.withOwn(20).sizes(kg);
    expect(sizes.where((size) => size == 20), hasLength(1));
  });

  test('is stored as numbers, and nothing means the usual ones', () {
    final gym = usual.copyWith(low: 2, high: 2.5, heaviest: 40).withOwn(28.5);

    expect(gym.stored, [2, 2.5, 40, 28.5]);
    expect(Dumbbells.of(gym.stored, kg).sizes(kg), gym.sizes(kg));
    expect(Dumbbells.of(const [], kg).stored, usual.stored);
    expect(Dumbbells.of(const [0, 2, 50], kg).stored, usual.stored);
  });

  test('minus and plus stop at the sizes', () {
    final grid = usual.withOwn(28.5).grid(kg);

    expect([grid.next(28, 1), grid.next(28.5, 1)], [28.5, 30]);
    expect([grid.next(30, -1), grid.next(28.5, -1)], [28.5, 28]);
    expect([grid.next(9, 1), grid.next(10, 1), grid.next(1, -1)], [10, 12, 0]);
    // A weight beside the sizes goes to the next one.
    expect([grid.next(29, 1), grid.next(29, -1)], [30, 28.5]);
  });

  test('no weight is out of reach above the heaviest one', () {
    final grid = usual.grid(kg);

    expect(
      [grid.next(50, 1), grid.next(52, 1), grid.next(52, -1)],
      [52, 54, 50],
    );
    expect(grid.valueAt(grid.positionOf(heaviestShown)), heaviestShown);
  });

  test('every size has its own whole place', () {
    final gym = usual.withOwn(28.5);
    final grid = gym.grid(kg);

    for (final (i, size) in gym.sizes(kg).indexed) {
      expect(grid.positionOf(size), closeTo(i + 1, 1e-9));
      expect(grid.valueAt(i + 1), size);
    }
    expect(grid, gym.grid(kg));
    expect(grid, isNot(usual.grid(kg)));
  });
}
