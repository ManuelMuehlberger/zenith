import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/mood.dart';
import 'package:zenith/domain/mood_changes.dart';

import '../helpers/mood_history.dart';

(List<MoodEntry>, MoodSpan) _of(
  List<(int, int)> rated, [
  Timeframe frame = Timeframe.all,
]) {
  final all = moodList(rated);
  return (all, moodSpan(frame, all, first: all.first.at, today: moodToday));
}

MoodHead _head(List<(int, int)> rated, [Timeframe frame = Timeframe.all]) {
  final (all, span) = _of(rated, frame);
  return moodHead(all, span);
}

/// A month of the given mood, twice a week, ending [ago] days back.
List<(int, int)> _month(int ago, int mood) => [
  for (var day = ago + 27; day >= ago; day -= 3) (day, mood),
];

void main() {
  test('a step of a quarter is a change', () {
    expect(moodTrend(0.25), MoodTrend.brighter);
    expect(moodTrend(-0.25), MoodTrend.darker);
    expect(moodTrend(0.2), MoodTrend.steady);
  });

  test('a long history compares the last 3 months with the 3 before', () {
    final head = _head(
      [..._month(100, 2), ..._month(30, 4), ..._month(0, 4)]
        ..insert(0, (300, 3)),
    );

    expect(head.compare, MoodCompare.lastThreeMonths);
    expect(head.trend, MoodTrend.brighter);
  });

  test('a shorter one compares 4 weeks, or two halves', () {
    expect(
      _head([(60, 4), ..._month(30, 4), ..._month(0, 2)]).trend,
      MoodTrend.darker,
    );
    final short = _head([(9, 3), (8, 3), (1, 3), (0, 3)]);
    expect(short.compare, MoodCompare.lately);
    expect(short.trend, MoodTrend.steady);
  });

  test('a timeframe compares with the one before', () {
    final rated = [(100, 3), (13, 2), (12, 2), (3, 4), (2, 4)];

    final head = _head(rated, Timeframe.days7);
    expect(head.compare, MoodCompare.weekBefore);
    expect(head.trend, MoodTrend.brighter);
    expect(_head(rated, Timeframe.weeks4).compare, MoodCompare.fourWeeksBefore);
    expect(
      _head(rated, Timeframe.months6).compare,
      MoodCompare.lastFourWeeks,
      reason: 'it is the whole history',
    );
  });

  test('too little to compare has no trend', () {
    expect(_head([(0, 3)]).trend, isNull);
    expect(_head([(100, 3), (3, 4), (2, 4)], Timeframe.days7).trend, isNull);
  });

  test('names the dark stretch and the drop into it', () {
    final (all, span) = _of([
      (400, 4),
      ..._month(150, 4),
      ..._month(120, 4),
      ..._month(90, 1),
      ..._month(60, 4),
      ..._month(30, 4),
      ..._month(0, 4),
    ]);

    final changes = moodChanges(all, span);
    final kinds = changes.map((c) => c.kind);
    expect(kinds, contains(MoodChangeKind.darkest));
    expect(kinds, contains(MoodChangeKind.drop));
    expect(kinds, contains(MoodChangeKind.lift));
    final darkest = changes.firstWhere((c) => c.dark);
    expect(darkest.to.isBefore(moodAgo(60)), isTrue);
    expect([
      for (final c in changes) c.from,
    ], [...changes.map((c) => c.from)]..sort());
  });

  test('a long good run is named where no brightest stretch covers it', () {
    final (all, span) = _of([
      (20, 2),
      (18, 4),
      (16, 5),
      (14, 4),
      (12, 4),
      (10, 4),
      (8, 4),
      (6, 4),
      (4, 4),
      (2, 4),
    ]);

    final run = moodChanges(
      all,
      span,
    ).singleWhere((c) => c.kind == MoodChangeKind.goodRun);
    expect(run.count, 9);
    expect(run.from, DateTime(2026, 12, 4));
  });

  test('the same mood throughout has no stretch and no jump', () {
    final (all, span) = _of([for (var d = 300; d >= 0; d -= 3) (d, 3)]);

    expect(moodChanges(all, span), isEmpty);
  });

  test('the dark stretch is named while it is recent and it got brighter', () {
    final (all, span) = _of([
      (300, 4),
      ..._month(150, 4),
      ..._month(120, 1),
      ..._month(90, 3),
      ..._month(60, 4),
      ..._month(30, 5),
      ..._month(0, 5),
    ]);
    final changes = moodChanges(all, span);

    final head = moodHead(all, span);
    expect(head.trend, MoodTrend.brighter);
    expect(moodTeaser(head, changes, span.today), isNotNull);
    expect(moodTeaser(head, changes, DateTime(2028)), isNull);
    expect(moodTeaser(head, const [], span.today), isNull);
  });
}
