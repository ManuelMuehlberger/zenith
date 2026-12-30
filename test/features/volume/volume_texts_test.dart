import 'package:zenith/domain/periods.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/features/volume/volume_texts.dart';

const _reps = VolumeTexts(unit: VolumeUnit.reps, weightUnit: WeightUnit.kg);
const _kg = VolumeTexts(unit: VolumeUnit.kg, weightUnit: WeightUnit.kg);
const _lb = VolumeTexts(unit: VolumeUnit.kg, weightUnit: WeightUnit.lb);

VolumeReport _report(
  double value, {
  UsualRange? usual,
  List<double> blocks = const [4, 42, 0],
}) => VolumeReport(
  unit: VolumeUnit.reps,
  total: VolumeAmount(
    value: value,
    usual: usual,
    verdict: usual == null ? UsualVerdict.noComparison : UsualVerdict.more,
  ),
  byMuscle: const {},
  blocks: [
    for (final reps in blocks)
      VolumeBlock(
        from: DateTime(2026),
        to: DateTime(2026),
        value: reps,
        inFrame: true,
      ),
  ],
  exercises: const [],
);

VolumeBlock _week(DateTime from, DateTime to) =>
    VolumeBlock(from: from, to: to, value: 0, inFrame: false);

void main() {
  test('writes whole reps and whole weights', () {
    expect(_reps.number(12.4), '12');
    expect(_reps.amount(1), '1 rep');
    expect(_kg.amount(1797.5), '1,798 kg');
    expect(_lb.amount(100), '220 lb');
  });

  test('names unit, muscle and span under the number', () {
    expect(_reps.caption(39, frame: Timeframe.days7), 'reps, last 7 days');
    expect(
      _reps.caption(1, frame: Timeframe.days7, muscle: Muscle.back),
      'Back, rep, last 7 days',
    );
    expect(_kg.caption(5, frame: Timeframe.weeks4), 'kg a week, last 4 weeks');
    expect(
      _reps.caption(5, frame: Timeframe.months6, week: '16 to 22 Dec'),
      'reps, 16 to 22 Dec',
    );
  });

  test('gives the verdict of the report', () {
    String say(VolumeReport report, {Timeframe frame = Timeframe.days7}) =>
        _reps.verdict(report, frame: frame, oneWeek: false);

    expect(say(_report(9, usual: const UsualRange(1, 2))), 'More than usual');
    expect(say(_report(9)), 'No comparison yet');
    expect(say(_report(0)), 'Not trained lately');
  });

  test('names the busiest week of six months', () {
    expect(
      _reps.verdict(_report(9), frame: Timeframe.months6, oneWeek: false),
      'Busiest week 42 reps',
    );
    expect(
      _reps.verdict(_report(9), frame: Timeframe.months6, oneWeek: true),
      'No comparison yet',
    );
    expect(
      _reps.verdict(_report(0), frame: Timeframe.months6, oneWeek: false),
      'Not trained lately',
    );
  });

  test('writes the usual range', () {
    expect(_reps.usual(const UsualRange(24, 33)), 'usual 24 to 33');
    expect(_reps.usual(const UsualRange(1, 1)), 'usual 1');
    expect(
      _kg.usual(const UsualRange(10400, 14000)),
      'usual 10,400 to 14,000 kg',
    );
  });

  test('writes the dates of a week', () {
    final now = DateTime(2026, 12, 22);
    expect(weekText(_week(DateTime(2026, 12, 16), now), now), '16 to 22 Dec');
    expect(
      weekText(_week(DateTime(2026, 11, 30), DateTime(2026, 12, 6)), now),
      '30 Nov to 6 Dec',
    );
    expect(
      weekText(_week(DateTime(2025, 12, 3), DateTime(2025, 12, 9)), now),
      '3 to 9 Dec 2025',
    );
    // Only the older end needs its year.
    expect(
      weekText(_week(DateTime(2025, 12, 29), DateTime(2026, 1, 4)), now),
      '29 Dec 2025 to 4 Jan',
    );
  });

  test('writes the span and the busiest time of All', () {
    expect(
      _reps.caption(5, frame: Timeframe.all, since: DateTime(2025, 8, 4)),
      'reps a week, since Aug 2025',
    );
    expect(
      _reps.caption(5, frame: Timeframe.all, week: 'May 2026'),
      'reps a week, May 2026',
    );
    expect(
      _reps.caption(0, frame: Timeframe.all),
      'reps a week, since the start',
    );
    final all = VolumeReport(
      unit: VolumeUnit.reps,
      period: PeriodUnit.quarter,
      total: const VolumeAmount(value: 20, verdict: UsualVerdict.noComparison),
      byMuscle: const {},
      blocks: _report(0).blocks,
      exercises: const [],
    );
    expect(
      _reps.verdict(all, frame: Timeframe.all, oneWeek: false),
      'Busiest quarter 42 reps a week',
    );
    expect(
      weekText(
        _week(DateTime(2026, 5), DateTime(2026, 5, 31)),
        DateTime(2026, 12),
        PeriodUnit.month,
      ),
      'May 2026',
    );
  });

  test('the caption names the part', () {
    expect(
      _reps.caption(
        62,
        frame: Timeframe.days7,
        muscle: Muscle.back,
        part: MusclePart.lats,
      ),
      'Lats, reps, last 7 days',
    );
  });
}
