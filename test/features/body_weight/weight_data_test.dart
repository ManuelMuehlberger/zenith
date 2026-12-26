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
    expect(data.change, isNull);
  });

  test('has a value but no change with one entry', () {
    final data = _data([_on(2026, 12, 22, 78.4)]);

    expect(data.todayValue, 78.4);
    expect(data.earlier, isEmpty);
    expect(data.change, isNull);
    expect(data.nameOf(0), 'Today');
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
      _on(2026, 12, 9, 75),
      _on(2026, 12, 21, 77),
      _on(2026, 12, 22, 78),
    ]);

    expect(
      [for (var i = 0; i < 3; i++) data.nameOf(i)],
      ['Wed 9 Dec', 'Yesterday', 'Today'],
    );
  });

  test('says of an average what it is and which time it covers', () {
    String last(Timeframe frame, int count) {
      final data = _data(days(count, ago: 0), frame: frame);
      return data.nameOf(data.points.length - 2);
    }

    expect(last(Timeframe.months6, 400), '14 to 20 Dec, average');
    expect(last(Timeframe.all, 400), 'November 2026, average');
  });

  test('names weekdays, dates, months or years below the chart', () {
    List<String> names(int count, Timeframe frame) => [
      for (final name in _data(
        days(count, ago: 0),
        frame: frame,
      ).scene(null).names)
        name.text,
    ];

    expect(names(40, Timeframe.days7).last, 'Today');
    expect(names(40, Timeframe.days7), hasLength(7));
    expect(names(40, Timeframe.weeks4), hasLength(4));
    expect(names(400, Timeframe.months6), contains('Dec'));
    expect(names(1500, Timeframe.all), ['2023', '2024', '2025', '2026']);
  });

  test('shows the days behind an average', () {
    final book = WeightBook(entries: days(400, ago: 0));
    final data = WeightData.read(
      book.stores,
      Timeframe.months6,
      zoom: (DateTime(2026, 11, 9), DateTime(2026, 11, 15)),
    );

    expect(data.points, hasLength(7));
    expect(data.nameOf(0), 'Mon 9 Nov');
    // The change is still the one of the timeframe.
    expect(data.change!.$2, 'in 6 months');
  });

  test('finds the point closest to a day', () {
    final data = _data([
      _on(2026, 12, 10, 75),
      _on(2026, 12, 14, 77),
      _on(2026, 12, 20, 78),
    ]);

    expect(data.pointAt(-30), 0);
    expect(data.pointAt(-9), 1);
    expect(data.pointAt(-4.9), 2);
    expect(data.pointAt(0), 2);
  });

  test('says the change with a real minus, or Same', () {
    final down = _data([_on(2026, 11, 1, 80), _on(2026, 12, 20, 78.5)]);
    final same = _data([_on(2026, 11, 1, 80), _on(2026, 12, 20, 80.01)]);

    expect(down.change, ('−1.5 kg', 'in 4 weeks'));
    expect(same.change, ('Same', 'in 4 weeks'));
  });

  test('says the change in pounds too', () {
    final data = _data([
      _on(2026, 11, 1, 80),
      _on(2026, 12, 20, 79),
    ], unit: WeightUnit.lb);

    expect(data.change!.$1, '−2.2 lb');
  });

  test('names the month over six months only while the data is young', () {
    final young = _data(days(40), frame: Timeframe.months6);
    final old = _data(days(400), frame: Timeframe.months6);

    expect(young.change!.$2, 'since November');
    expect(old.change!.$2, 'in 6 months');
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
