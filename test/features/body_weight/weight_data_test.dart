import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/features/body_weight/weight_data.dart';

import 'body_weight_harness.dart';

WeightData _data(
  List<BodyWeightEntry> entries, {
  WeightUnit unit = WeightUnit.kg,
  Timeframe frame = Timeframe.weeks4,
}) => WeightData.read(WeightBook(entries: entries, unit: unit).stores, frame);

BodyWeightEntry _on(int year, int month, int day, double kg) =>
    BodyWeightEntry(date: DateTime(year, month, day), kg: kg);

void main() {
  test('starts at 70 kg without an entry', () {
    final data = _data(const []);

    expect(data.startKg, 70);
    expect(data.earlier, isEmpty);
    expect(data.todayValue, isNull);
    expect(data.changeText, isNull);
  });

  test('has a value but no change with one entry', () {
    final data = _data([_on(2026, 12, 22, 78.4)]);

    expect(data.todayValue, 78.4);
    expect(data.earlier, isEmpty);
    expect(data.changeText, isNull);
    expect(data.firstRecent, 0);
    expect(data.dayOf(0), 'Today');
  });

  test('turns pounds into kg and back without drifting', () {
    final data = _data([_on(2026, 12, 20, 78.4)], unit: WeightUnit.lb);

    expect(data.values, [172.8]);
    expect(data.step, 0.1);
    expect(data.shown(data.kgOf(173)), 173);
    expect(data.amount(172.8), '172.8 lb');
  });

  test('keeps the ruler inside its range', () {
    expect(_data(const []).rounded(19.9), 20);
    expect(_data(const []).rounded(300.1), 300);
    final pounds = _data(const [], unit: WeightUnit.lb);
    expect(pounds.rounded(43), 44);
    expect(pounds.rounded(661), 660);
  });

  test('names the days', () {
    final data = _data([
      _on(2025, 12, 19, 75),
      _on(2026, 12, 20, 77),
      _on(2026, 12, 21, 78),
    ]);

    expect(
      [data.dayOf(0), data.dayOf(1), data.dayOf(2)],
      ['19 December 2025', '20 December', 'Yesterday'],
    );
  });

  test('says the change with a real minus, or Same', () {
    final down = _data([_on(2026, 11, 1, 80), _on(2026, 12, 20, 78.5)]);
    final same = _data([_on(2026, 11, 1, 80), _on(2026, 12, 20, 80.01)]);

    expect(down.changeText, '−1.5 kg in 4 weeks');
    expect(same.changeText, 'Same in 4 weeks');
  });

  test('says the change in pounds too', () {
    final data = _data([
      _on(2026, 11, 1, 80),
      _on(2026, 12, 20, 79),
    ], unit: WeightUnit.lb);

    expect(data.changeText, startsWith('−2.2 lb '));
  });

  test('names the month over six months only while the data is young', () {
    final young = _data(days(40), frame: Timeframe.months6);
    final old = _data(days(400), frame: Timeframe.months6);

    expect(young.changeText, endsWith('since November'));
    expect(old.changeText, endsWith('in 6 months'));
  });

  test('marks where the timeframe starts', () {
    final data = _data(days(40), frame: Timeframe.days7);

    expect(data.entries[data.firstRecent].date, DateTime(2026, 12, 15));
  });

  test('knows the long times without an entry, also up to today', () {
    final breaks = _data([
      _on(2026, 1, 5, 78),
      _on(2026, 1, 12, 78),
      _on(2026, 1, 19, 78),
      _on(2026, 7, 6, 77),
      _on(2026, 7, 13, 77),
    ]).breaks;

    expect([for (final rest in breaks) rest.after], [2, 4]);
    expect([for (final rest in breaks) rest.length], ['6 months', '5 months']);
    expect(_data(const []).breaks, isEmpty);
  });
}
