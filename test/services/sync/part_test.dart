import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/services/sync/part.dart';
import 'package:zenith/services/sync/stamp.dart';

String _writer(int phone) => '$phone' * 16;
String _stamp(int time, [int phone = 1]) => Stamp.next(
  now: DateTime.fromMillisecondsSinceEpoch(time),
  writer: _writer(phone),
);

/// Few keys, times and values, so that they often meet, also with equal stamps
/// and different values.
Book _random(Random random) => {
  for (var i = 0; i < 12; i++)
    'plan/${random.nextInt(8)}/name': Part(
      _stamp(random.nextInt(4), 1 + random.nextInt(2)),
      random.nextInt(4) == 0 ? null : '"${random.nextInt(3)}"',
      over: random.nextInt(4) == 0 ? _stamp(random.nextInt(2)) : null,
    ),
};

Book _joined(Book a, Book b) => {...a, ...join(a, b, own: const {}).changes};

void main() {
  test('joining does not depend on the order or on repeats', () {
    var ties = 0;
    for (var seed = 0; seed < 2000; seed++) {
      final random = Random(seed);
      final [a, b, c] = [for (var i = 0; i < 3; i++) _random(random)];
      for (final key in a.keys) {
        if (b[key]?.stamp == a[key]!.stamp && b[key] != a[key]) ties++;
      }
      expect(_joined(a, b), _joined(b, a), reason: 'seed $seed');
      expect(
        _joined(_joined(a, b), c),
        _joined(a, _joined(b, c)),
        reason: 'seed $seed',
      );
      expect(join(a, a, own: const {}).changes, isEmpty);
      expect(join(_joined(a, b), b, own: const {}).changes, isEmpty);
    }
    expect(ties, greaterThan(1000));
  });

  test('the later version counts, also if it says gone', () {
    final early = Part(_stamp(1), '"a"');
    final late = Part(_stamp(2), null);
    expect(late.wins(early), isTrue);
    expect(early.wins(late), isFalse);
    expect(early.wins(early), isFalse);
  });

  test('with equal stamps what is there counts before what is gone', () {
    final there = Part(_stamp(1), '"a"');
    final gone = Part(_stamp(1), null);
    expect(there.wins(gone), isTrue);
    expect(gone.wins(there), isFalse);
  });

  group('a version of this phone that is replaced', () {
    final own = {_writer(1)};
    Set<String> lost(Part mine, Part theirs) =>
        join({'k': mine}, {'k': theirs}, own: own).lost;

    test('is lost if the other phone had not seen it', () {
      expect(lost(Part(_stamp(1), '"a"'), Part(_stamp(2, 2), '"b"')), {'k'});
      expect(lost(Part(_stamp(1), '"a"'), Part(_stamp(2, 2), null)), {'k'});
    });

    test('is not lost if it was seen, or is the same', () {
      final mine = Part(_stamp(1), '"a"');
      expect(lost(mine, Part(_stamp(2, 2), '"b"', over: mine.stamp)), isEmpty);
      expect(lost(mine, Part(_stamp(2, 2), '"a"')), isEmpty);
    });

    test('is not lost if it stays, or was not from here', () {
      expect(lost(Part(_stamp(3), '"a"'), Part(_stamp(2, 2), '"b"')), isEmpty);
      expect(
        lost(Part(_stamp(1, 3), '"a"'), Part(_stamp(2, 2), '"b"')),
        isEmpty,
      );
    });
  });

  test('the latest stamp is the last one of all', () {
    final book = {'a': Part(_stamp(1), '1'), 'b': Part(_stamp(3), '1')};
    expect(latestStamp(book, null), _stamp(3));
    expect(latestStamp(book, _stamp(9)), _stamp(9));
    expect(latestStamp({}, null), isNull);
  });
}
