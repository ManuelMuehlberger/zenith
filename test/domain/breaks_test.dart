import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/breaks.dart';

final _today = DateTime(2026, 12, 22, 18);

List<TimeBreak> _breaks(List<int> ago) => breaksIn([
  for (final days in ago) _today.subtract(Duration(days: days)),
], _today);

void main() {
  test('starts at six weeks for something done every week', () {
    expect(_breaks([69, 62, 55, 48, 41]), isEmpty);
    expect(_breaks([69, 62, 55, 48, 6]).single.after, 3);
    expect(_breaks([69, 62, 55, 49, 42]).single.after, 4);
    expect(_breaks([]), isEmpty);
  });

  test('takes longer for something that is always rare', () {
    expect(_breaks([600, 540, 480, 300, 240, 180, 120, 60]), isEmpty);
    expect(_breaks([600, 540, 480, 290, 240, 180, 120, 60]).single.after, 2);
    // Two entries far apart are one all the same.
    expect(_breaks([181, 0]), isEmpty);
    expect(_breaks([182, 0]).single.days, 182);
  });

  test('one long break among a few entries is not what is usual', () {
    expect(_breaks([173, 164, 2]).single.after, 1);
  });

  test('some of the entries are judged by all of them', () {
    final some = [
      for (final ago in [164, 2]) _today.subtract(Duration(days: ago)),
    ];

    expect(breaksIn(some, _today), isEmpty);
    expect(breaksIn(some, _today, least: 42).single.days, 162);
  });

  test('says how long it was', () {
    String text(int days) => TimeBreak(
      after: 0,
      from: DateTime(2023),
      to: DateTime(2023, 1, 1 + days),
    ).length;

    expect(text(42), '6 weeks');
    expect(text(59), '8 weeks');
    expect(text(61), '2 months');
    expect(text(365), '12 months');
    expect(text(800), '2 years');
  });

  test('holds the days between its ends', () {
    final rest = TimeBreak(
      after: 0,
      from: DateTime(2026),
      to: DateTime(2026, 3),
    );

    expect(rest.holds(DateTime(2026, 2)), isTrue);
    expect(rest.holds(DateTime(2026)), isFalse);
    expect(rest.holds(DateTime(2026, 3)), isFalse);
  });

  group('folded axis', () {
    final start = DateTime(2026);
    DateTime day(int after) => DateTime(2026, 1, 1 + after);
    FoldedAxis axis(List<int> days, int end, {bool whole = false}) =>
        FoldedAxis(
          start,
          day(end),
          dates: [for (final d in days) day(d)],
          width: 100,
          fold: 20,
          newest: 5,
          whole: whole,
        );

    test('gives a break its fold and shares the rest by days', () {
      final folded = axis([0, 10, 210, 220], 220);
      final fold = folded.folds.single;

      expect((fold.from, fold.to, fold.open), (40, 60, false));
      expect(folded.placeOf(day(10)), 40);
      expect(folded.placeOf(day(210)), 60);
      expect(folded.placeOf(day(5)), 20);
      expect(folded.placeOf(day(220)), 100);
      expect(folded.placeOf(day(-1)), lessThan(0));
      expect(folded.daysAt(20), 5);
      expect(folded.daysAt(50), 110);
      expect(folded.daysAt(100), 220);
    });

    test('folds a break up to the end at the right edge', () {
      final fold = axis([0, 10], 210).folds.single;

      expect((fold.from, fold.to, fold.open), (80, 100, true));
    });

    test('folds what is in sight of a break that began before', () {
      final fold = FoldedAxis(
        day(100),
        day(220),
        dates: [day(0), day(10), day(210), day(220)],
        width: 100,
        fold: 20,
      ).folds.single;

      expect((fold.from, fold.to), (0, 20));
    });

    test('keeps a workout just before the end and whole steps', () {
      final folded = axis([0, 7, 207], 207, whole: true);
      final fold = folded.folds.single;

      expect((fold.from, fold.to), (75, 95));
      expect(folded.placeOf(day(207)), 95);
    });

    test('takes less than half of the width for many breaks', () {
      final folds = axis([0, 200, 400, 600, 800], 800).folds;

      expect(folds, hasLength(4));
      expect(folds.first.to - folds.first.from, closeTo(11.25, 1e-9));
    });

    test('has no fold without a break or where all of it is one', () {
      expect(axis([0, 10, 20], 20).folds, isEmpty);
      expect(
        FoldedAxis(
          day(100),
          day(120),
          dates: [day(0)],
          width: 100,
          fold: 20,
        ).folds,
        isEmpty,
      );
    });
  });
}
