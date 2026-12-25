import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/mood.dart';
import 'package:zenith/domain/mood_changes.dart';
import 'package:zenith/domain/mood_groups.dart';
import 'package:zenith/domain/mood_wording.dart';
import 'package:zenith/domain/periods.dart';

final _today = DateTime(2026, 12, 22);

MoodHead _head({
  int rated = 50,
  int inSpan = 10,
  MoodTrend? trend = MoodTrend.brighter,
  MoodCompare compare = MoodCompare.weekBefore,
}) => (rated: rated, inSpan: inSpan, trend: trend, compare: compare);

MoodBin _bin(DateTime from, DateTime to, [PeriodUnit? period]) =>
    MoodBin(from: from, to: to, period: period, entries: const [0], mean: 3);

void main() {
  test('the headline is a change, never a verdict', () {
    expect(moodTitle(_head(), Timeframe.all), 'Brighter lately');
    expect(moodTitle(_head(), Timeframe.days7), 'Brighter');
    expect(
      moodTitle(_head(trend: MoodTrend.darker), Timeframe.days7),
      'Darker',
    );
    expect(
      moodNote(_head(trend: MoodTrend.steady), Timeframe.days7),
      'like the week before',
    );
    expect(moodNote(_head(), Timeframe.days7), 'than the week before');
    expect(
      moodNote(_head(compare: MoodCompare.lastThreeMonths), Timeframe.all),
      'the last 3 months, against the 3 before',
    );
  });

  test('says what is missing', () {
    expect(moodTitle(_head(rated: 0), Timeframe.all), 'No moods yet');
    expect(
      moodTitle(_head(rated: 1, inSpan: 1), Timeframe.all),
      'Your first mood',
    );
    expect(moodTitle(_head(inSpan: 0), Timeframe.days7), 'No moods');
    expect(
      moodNote(_head(inSpan: 0), Timeframe.days7),
      'none rated in the last 7 days',
    );
    expect(moodTitle(_head(inSpan: 3, trend: null), Timeframe.all), '3 moods');
    expect(
      moodNote(_head(trend: null), Timeframe.all),
      'a few more show a pattern',
    );
  });

  test('writes dates and months', () {
    final july = DateTime(2025, 7);
    expect(moodMonths(july, DateTime(2025, 7, 31)), 'July 2025');
    expect(moodMonths(july, DateTime(2025, 8, 31)), 'July to August 2025');
    expect(
      moodMonths(DateTime(2025, 12), DateTime(2026, 1, 31)),
      'December 2025 to January 2026',
    );
    expect(moodDay(DateTime(2026, 12, 21), _today), 'Mon 21 Dec');
    expect(moodDay(DateTime(2025, 7, 30), _today), 'Wed 30 Jul 2025');
    expect(
      moodDates(
        DateTime(2026, 11, 18),
        DateTime(2026, 11, 24),
        MoodUnit.week,
        _today,
      ),
      '18 Nov to 24 Nov',
    );
  });

  test('names the dark stretch of the card', () {
    MoodChange stretch(DateTime from, DateTime to) =>
        MoodChange(MoodChangeKind.darkest, from, to);

    expect(
      moodTeaserText(stretch(DateTime(2026, 7), DateTime(2026, 8, 31))),
      'after a dark stretch, Jul to Aug 2026',
    );
    expect(
      moodTeaserText(stretch(DateTime(2026, 7), DateTime(2026, 7, 31))),
      'after a dark stretch, July 2026',
    );
    expect(
      moodTeaserText(stretch(DateTime(2025, 12), DateTime(2026, 2, 28))),
      'after a dark stretch, until February 2026',
    );
  });

  test('a drop names both columns', () {
    final june = _bin(
      DateTime(2025, 6),
      DateTime(2025, 6, 30),
      PeriodUnit.month,
    );
    final july = _bin(
      DateTime(2025, 7),
      DateTime(2025, 7, 31),
      PeriodUnit.month,
    );
    final drop = MoodChange(
      MoodChangeKind.drop,
      june.from,
      july.to,
      before: june,
      after: july,
    );

    expect(moodChangeTitle(drop), 'Biggest drop');
    expect(
      moodChangeText(drop, MoodUnit.month, _today),
      'from June to July 2025',
    );
    expect(moodBinName(june, MoodUnit.month, _today), 'June 2025');
    expect(moodBefore(june, MoodUnit.month), 'June');

    final spring = _bin(
      DateTime(2025, 4),
      DateTime(2025, 6, 30),
      PeriodUnit.quarter,
    );
    final summer = _bin(
      DateTime(2025, 7),
      DateTime(2025, 9, 30),
      PeriodUnit.quarter,
    );
    final quarters = MoodChange(
      MoodChangeKind.drop,
      spring.from,
      summer.to,
      before: spring,
      after: summer,
    );
    expect(
      moodChangeText(quarters, MoodUnit.month, _today),
      'from Apr to Jun 2025, to Jul to Sep 2025',
    );

    final week = _bin(DateTime(2026, 12, 2), DateTime(2026, 12, 8));
    final next = _bin(DateTime(2026, 12, 9), DateTime(2026, 12, 15));
    final lift = MoodChange(
      MoodChangeKind.lift,
      week.from,
      next.to,
      before: week,
      after: next,
    );
    expect(
      moodChangeText(lift, MoodUnit.week, _today),
      'from 2 Dec to 8 Dec, to 9 Dec to 15 Dec',
    );
    expect(moodBefore(week, MoodUnit.week), 'the week before');
  });

  test('names a good run by its length', () {
    final run = MoodChange(
      MoodChangeKind.goodRun,
      DateTime(2026, 9, 26),
      DateTime(2026, 10, 22),
      count: 7,
    );

    expect(moodChangeTitle(run), '7 good or great in a row');
    expect(moodChangeText(run, MoodUnit.week, _today), '26 Sep to 22 Oct');
  });

  test('says which group stands out', () {
    MoodGroup group(int? high, int? low) => MoodGroup(
      kind: MoodGroupKind.weekday,
      differences: const [],
      brightest: high,
      darkest: low,
    );

    expect(moodGroupTitle(MoodGroupKind.timeOfDay), 'By time of day');
    expect(moodGroupNames(MoodGroupKind.timeOfDay).first, 'Morning');
    expect(
      moodGroupLine(group(5, 0)),
      'Brightest on Saturdays, darkest on Mondays',
    );
    expect(moodGroupLine(group(5, null)), 'Brightest on Saturdays');
    expect(moodGroupLine(group(null, 0)), 'Darkest on Mondays');
    expect(moodGroupLine(group(null, null)), 'Much the same');
  });
}
