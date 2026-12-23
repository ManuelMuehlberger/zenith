import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/muscle.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/features/insights/insights_texts.dart';

void main() {
  final today = DateTime(2026, 12, 22);

  test('names the days of covers and calendar', () {
    expect(shortDateText(DateTime(2026, 12)), '1 Dec');
    expect(shortDateText(today), '22 Dec');
    expect(coverDayText(today, today), 'Today');
    expect(coverDayText(DateTime(2026, 12, 21), today), 'Yesterday');
    expect(coverDayText(DateTime(2026, 12, 16), today), 'Wed 16');
    expect(longDayText(DateTime(2026, 11, 26)), 'Thu 26 November');
    expect(longDayText(DateTime(2026, 12, 31)), 'Thu 31 December');
  });

  test('never writes +0%', () {
    expect(percentText(null), 'Not yet');
    expect(percentText(0.3), 'Same');
    expect(percentText(-0.3), 'Same');
    expect(percentText(13.2), '+13%');
    expect(percentText(-4), '−4%');
  });

  test('names the month only for six months that start inside them', () {
    final august = DateTime(2026, 8, 17);

    expect(spanText(Timeframe.days7, august, today), 'in 7 days');
    expect(spanText(Timeframe.weeks4, august, today), 'in 4 weeks');
    expect(spanText(Timeframe.months6, august, today), 'since August');
    expect(spanText(Timeframe.months6, DateTime(2025), today), 'in 6 months');
    expect(spanText(Timeframe.months6, null, today), 'in 6 months');
  });

  test('writes the change of the body weight', () {
    String change(double kg, [WeightUnit unit = WeightUnit.kg]) =>
        weightChangeText(kg, unit, 'in 7 days');

    expect(change(0.3), '+0.3 kg in 7 days');
    expect(change(-1), '−1.0 kg in 7 days');
    expect(change(0.01), 'Same in 7 days');
    expect(change(1, WeightUnit.lb), '+2.2 lb in 7 days');
  });

  test('names two muscles at most', () {
    expect(musclesText([]), '');
    expect(musclesText([Muscle.chest]), 'Chest');
    expect(musclesText([Muscle.chest, Muscle.back]), 'Chest, Back');
    expect(musclesText(Muscle.values.sublist(0, 5)), 'Chest, Back and 3 more');
  });
}
