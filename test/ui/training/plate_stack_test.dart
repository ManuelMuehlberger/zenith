import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/ui/training/plate_stack.dart';

PlateStack _stack(List<double> load, {double room = 10}) =>
    PlateStack(wide: (_) => 1, room: room)..show(load, still: true);

List<double> _weights(PlateStack stack) => [
  for (final plate in stack.all) plate.weight,
];

void _settle(PlateStack stack) {
  var steps = 0;
  while (stack.step(.2)) {
    expect(++steps, lessThan(200));
  }
}

void main() {
  test('a heavier plate opens a gap between the others', () {
    final stack = _stack([25, 5]);
    final outer = stack.all.last;
    final before = outer.middle;

    stack.show([25, 10, 5]);
    expect(_weights(stack), [25, 10, 5]);
    expect(outer.middle, before);
    stack
      ..step(.2)
      ..step(.2);
    expect(outer.middle, greaterThan(before));
    _settle(stack);
    expect(outer.middle, closeTo(before + 1.015, 1e-9));
  });

  test('of equal plates the outer one is new, and the outer one leaves', () {
    final stack = _stack([20, 10]);
    final first = stack.all.first;

    stack.show([20, 20, 10]);
    expect(stack.all.first, same(first));
    expect([for (final plate in stack.all) plate.grown], [1, 0, 1]);
    _settle(stack);
    stack.show([20, 10]);
    expect([for (final plate in stack.all) plate.leaves], [false, true, false]);
    expect(stack.placeOf(stack.all.elementAt(1)), isNull);
    expect(stack.placeOf(stack.all.last), 1);
    _settle(stack);
    expect(_weights(stack), [20, 10]);
  });

  test('many plates get thinner and stay in the room', () {
    final stack = _stack(List.filled(12, 25), room: 3);

    expect(stack.thick, lessThan(.3));
    expect(stack.end, closeTo(3, 1e-9));
    expect(_stack([]).end, 0);
  });

  test('the clip comes with the first plate and leaves with the last', () {
    final stack = _stack([]);
    expect(stack.clipped, 0);

    stack
      ..show([25])
      ..step(.2)
      ..step(.2);
    expect(stack.clipped, inExclusiveRange(0, 1));
    _settle(stack);
    expect(stack.clipped, 1);

    // One of two leaves: the clip stays on.
    stack
      ..show([25, 5], still: true)
      ..show([25])
      ..step(.2);
    expect(stack.clipped, 1);
    _settle(stack);
    stack
      ..show([])
      ..step(.2)
      ..step(.2);
    expect(stack.clipped, inExclusiveRange(0, 1));
  });
}
