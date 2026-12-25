import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/features/strength/strength_texts.dart';

void main() {
  test('writes estimates in whole numbers of the unit', () {
    expect(wholeWeightText(75.999, WeightUnit.kg), '76 kg');
    expect(wholeWeightText(100, WeightUnit.lb), '220 lb');
    expect(spanText(25.8, 30, WeightUnit.kg), '26 to 30 kg');
    expect(spanText(30.1, 30, WeightUnit.kg), '30 kg');
    expect(spanText(3, 30, WeightUnit.kg), '3 to 30 kg');
  });

  test('knows whether the timeframe has a workout', () {
    final today = DateTime(2026, 12, 22);
    final dates = [DateTime(2026, 12, 15)];

    expect(trainedIn(dates, Timeframe.days7, today), isFalse);
    expect(trainedIn(dates, Timeframe.weeks4, today), isTrue);
  });

  test('writes shares and dates for the waves', () {
    expect(shareText(0.124), '+12%');
    expect(shareText(0.001), 'Same');
    expect(shortDayText(DateTime(2026, 12, 5)), '5 Dec');
    expect(shortMonthText(DateTime(2025, 1, 5)), 'Jan 2025');
    expect(monthYearText(DateTime(2025, 1, 5)), 'January 2025');
  });

  test('says how long an exercise was left out', () {
    String text(int days) =>
        breakText(DateTime(2023), DateTime(2023, 1, 1 + days));

    expect(text(42), '6 weeks off');
    expect(text(59), '8 weeks off');
    expect(text(61), '2 months off');
    expect(text(365), '12 months off');
    expect(text(800), '2 years off');
  });
}
