import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/periods.dart';
import 'package:zenith/domain/wording.dart';

List<String> _named(DateTime first, DateTime today) => [
  for (final p in periodsOf(first, today)) periodText(p.from, p.to, p.unit),
];

void main() {
  group('the shown timeframe', () {
    final today = DateTime(2026, 12, 29);
    Timeframe shown(Timeframe? chosen, int? daysAgo) => shownTimeframe(
      chosen,
      first: daysAgo == null ? null : DateTime(2026, 12, 29 - daysAgo, 23, 30),
      today: today,
    );

    test('without a choice is 4 weeks from 28 days of history on', () {
      expect(shown(null, null), Timeframe.days7);
      expect(shown(null, 0), Timeframe.days7);
      expect(shown(null, 27), Timeframe.days7);
      expect(shown(null, 28), Timeframe.weeks4);
      expect(shown(null, 400), Timeframe.weeks4);
    });

    test('is the choice after the first week', () {
      for (final frame in Timeframe.values) {
        expect(shown(frame, 7), frame);
      }
    });

    test('falls back to 7 days for what the first week cannot offer', () {
      expect(shown(Timeframe.weeks4, 6), Timeframe.days7);
      expect(shown(Timeframe.months6, 6), Timeframe.days7);
      expect(shown(Timeframe.all, 6), Timeframe.all);
      expect(shown(Timeframe.months6, null), Timeframe.days7);
    });
  });

  test('months up to 36, quarters up to 120, then years', () {
    expect(periodUnitFor(1), PeriodUnit.month);
    expect(periodUnitFor(36), PeriodUnit.month);
    expect(periodUnitFor(37), PeriodUnit.quarter);
    expect(periodUnitFor(120), PeriodUnit.quarter);
    expect(periodUnitFor(121), PeriodUnit.year);
    expect(monthsSpanned(DateTime(2024, 1, 31), DateTime(2026, 12, 1)), 36);
    expect(monthsSpanned(DateTime(2026, 12, 1), DateTime(2026, 12, 1)), 1);
  });

  test('the first and the last period are cut to the history', () {
    final periods = periodsOf(
      DateTime(2026, 10, 20, 18),
      DateTime(2026, 12, 22, 9),
    );

    expect(
      [for (final p in periods) (p.from, p.to, p.days)],
      [
        (DateTime(2026, 10, 20), DateTime(2026, 10, 31), 12),
        (DateTime(2026, 11), DateTime(2026, 11, 30), 30),
        (DateTime(2026, 12), DateTime(2026, 12, 22), 22),
      ],
    );
  });

  test('quarters and years follow the calendar', () {
    expect(_named(DateTime(2023, 2, 3), DateTime(2026, 4, 2)).take(2), [
      'Feb to Mar 2023',
      'Apr to Jun 2023',
    ]);
    expect(
      _named(DateTime(2023, 3, 3), DateTime(2026, 4, 2)).first,
      'March 2023',
    );
    expect(_named(DateTime(2016, 7, 3), DateTime(2026, 12, 2)).first, '2016');
    expect(
      periodsOf(DateTime(2016, 7, 3), DateTime(2026, 12, 2)),
      hasLength(11),
    );
  });

  test('nothing before the first workout', () {
    expect(periodsOf(DateTime(2027), DateTime(2026)), isEmpty);
    expect(periodsOf(DateTime(2026, 5, 5), DateTime(2026, 5, 5)), hasLength(1));
  });

  test('an average is over the real weeks, at least one', () {
    expect(weeksOf(1), 1);
    expect(weeksOf(7), 1);
    expect(weeksOf(21), 3);
    expect(weeksOf(10), closeTo(10 / 7, 1e-9));
  });
}
