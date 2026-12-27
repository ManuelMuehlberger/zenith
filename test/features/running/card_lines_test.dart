import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/features/running/card_lines.dart';

/// Six sets, three logged, the fourth active. The active one is 140 high, a
/// line 48.
List<String> _lines(double room, {int? open}) => [
  for (final line in cardLines(
    logged: [true, true, true, false, false, false],
    active: 3,
    room: room,
    lineHeight: 48,
    activeHeight: 140,
    open: open,
  ))
    switch (line) {
      SetLine(:final index) => '${index + 1}',
      DoneLine(:final count) => '$count done',
      MoreLine(:final count) => '$count more',
    },
];

void main() {
  test('shows every set when they fit', () {
    expect(_lines(380), ['1', '2', '3', '4', '5', '6']);
  });

  test('folds the logged sets first', () {
    expect(_lines(300), ['3 done', '4', '5', '6']);
  });

  test('then the following ones', () {
    expect(_lines(240), ['3 done', '4', '2 more']);
  });

  test('never folds the open set away', () {
    expect(_lines(10, open: 4), ['3 done', '4', '5', '6']);
    expect(_lines(10, open: 5), ['3 done', '4', '5', '6']);
    expect(_lines(10, open: 3), ['3 done', '4', '2 more']);
  });

  test('keeps the active set when nothing fits', () {
    expect(_lines(10), ['3 done', '4', '2 more']);
  });
}
