import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/features/strength/strength_texts.dart';

void main() {
  test('writes gains and losses, never a gain of zero', () {
    expect(percentText(12.6), '+13%');
    expect(percentText(-3.2), '−3%');
    expect(percentText(0.4), 'Same');
    expect(percentText(-0.4), 'Same');
    expect(percentText(null), 'Not yet');
  });

  test('writes estimates in whole numbers of the unit', () {
    expect(wholeWeightText(75.999, WeightUnit.kg), '76 kg');
    expect(wholeWeightText(100, WeightUnit.lb), '220 lb');
    expect(spanText(25.8, 30, WeightUnit.kg), '26 to 30 kg');
    expect(spanText(30.1, 30, WeightUnit.kg), '30 kg');
    expect(spanText(3, 30, WeightUnit.kg), '3 to 30 kg');
  });

  test('writes short dates, with the year for past years', () {
    final today = DateTime(2026, 12, 22);
    expect(shortDayText(DateTime(2026, 8, 19), today), '19 Aug');
    expect(shortDayText(today, today), '22 Dec');
    expect(shortDayText(DateTime(2025, 8, 19), today), '19 Aug 2025');
  });

  test('knows whether the timeframe has a workout', () {
    final today = DateTime(2026, 12, 22);
    final dates = [DateTime(2026, 12, 15)];

    expect(trainedIn(dates, Timeframe.days7, today), isFalse);
    expect(trainedIn(dates, Timeframe.weeks4, today), isTrue);
  });
}
