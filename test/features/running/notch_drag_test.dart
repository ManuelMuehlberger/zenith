import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/features/running/notch_drag.dart';

NotchDrag _drag({int from = 2}) =>
    NotchDrag(from: from, first: 0, last: 5, y: 500, time: Duration.zero);

/// The finger moved [up] pixels, [after] milliseconds after it came.
bool _move(NotchDrag drag, double up, {int after = 500}) =>
    drag.move(500 - up, Duration(milliseconds: after));

void main() {
  test('movements below 22 px do nothing', () {
    final drag = _drag();

    expect(_move(drag, 21), isFalse);

    expect(drag.slid, isFalse);
    expect(drag.target, 2);
  });

  test('the list follows slowly and pulls back', () {
    final drag = _drag();

    _move(drag, 0.4 * notchExtent);

    expect(drag.target, closeTo(2 + detent(0.4), 1e-9));
    expect(drag.target, lessThan(2.2));
  });

  test('clicks over at 0.6 of a notch, once', () {
    final drag = _drag();

    expect(_move(drag, 0.59 * notchExtent), isFalse);
    expect(_move(drag, 0.61 * notchExtent, after: 600), isTrue);
    expect(_move(drag, 0.7 * notchExtent, after: 700), isFalse);
    expect(drag.end(500 - 0.7 * notchExtent).to, 3);
  });

  test('let go earlier, it springs back', () {
    final drag = _drag();
    _move(drag, 80);

    expect(drag.end(420), (to: 2, clicked: false));
  });

  test('a flick moves exactly one exercise', () {
    final drag = _drag();
    _move(drag, 75, after: 40);

    expect(drag.end(425), (to: 3, clicked: true));
  });

  test('a fast movement shorter than 70 px is no flick', () {
    final drag = _drag();
    _move(drag, 65, after: 20);

    expect(drag.end(435).to, 2);
  });

  test('a long movement slower than 0.9 px per ms is no flick', () {
    final drag = _drag();
    // 0.6 of the speed counts for the first move: 0.75 px per ms.
    _move(drag, 80, after: 64);

    expect(drag.end(420).to, 2);
  });

  test('a quick drag passes one exercise, a long slow one several', () {
    final quick = _drag();
    _move(quick, 1000, after: 100);
    expect(quick.end(-500).to, 3);

    final slow = _drag();
    _move(slow, 1000, after: 900);
    expect(slow.end(-500).to, 5);
  });

  test('stops at the ends of the list', () {
    final drag = _drag(from: 0);

    _move(drag, -1000, after: 5000);

    expect(drag.target, closeTo(-detent(0.3), 1e-9));
    expect(drag.end(1500).to, 0);
  });
}
