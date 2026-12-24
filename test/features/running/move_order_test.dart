import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/features/running/move_order.dart';

/// Four exercises, the first is finished. The third is picked up.
MoveOrder _order() =>
    MoveOrder(from: 2, rowTop: 236, rowSlot: 68, count: 4, lowest: 1);

void main() {
  test('the row follows the finger and the others slide', () {
    final order = _order();

    expect(order.drag(-20), isFalse);
    expect(order.drag(-48), isTrue);

    expect(order.to, 1);
    expect(order.topOf(2), 168);
    // The one that was there moves down.
    expect(order.topOf(1), 236);
    expect(order.topOf(0), 100);
  });

  test('finished exercises stay above', () {
    final order = _order()..drag(-500);

    expect(order.to, 1);
  });

  test('let go, the row settles in its place', () {
    final order = _order()..drag(60);

    order.letGo();

    expect(order.held, isFalse);
    expect(order.to, 3);
    expect(order.topOf(2), 304);
    order.stored(order.to);
    expect(order.topOf(3), 304);
  });

  test('the list scrolls only at the edges, in the way of the finger', () {
    final order = _order();
    final add = order.topOf(4);

    order.scroll(1000, 1);
    expect(order.topOf(4), add);

    order.scroll(300, 1);
    expect(order.topOf(4), add - 5);
  });

  test('the moved row lies where the store put it', () {
    final order = MoveOrder(
      from: 3,
      rowTop: 204,
      rowSlot: 68,
      count: 5,
      lowest: 1,
    )..stored(2);

    expect((order.from, order.to), (2, 2));
    expect(order.topOf(2), 136);
  });
}
