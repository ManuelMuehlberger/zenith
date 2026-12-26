import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/profile.dart';
import 'package:zenith/features/body_weight/weight_data.dart';
import 'package:zenith/features/body_weight/weight_scene.dart';

import 'body_weight_harness.dart';

const _width = 366.0;

WeightData _data(List<BodyWeightEntry> entries, Timeframe frame) =>
    WeightData.read(WeightBook(entries: entries).stores, frame);

/// Two times of daily entries with half a year between them.
List<BodyWeightEntry> _twice() => [...days(90, ago: 260), ...days(60, ago: 0)];

WeightBlend _blend(WeightScene a, WeightScene b, double t) =>
    WeightBlend(a, b, t, width: _width);

void main() {
  test('days stand between the edges, and are found again', () {
    final axis = _data(
      days(28, ago: 0),
      Timeframe.weeks4,
    ).scene(null).axis(_width);

    expect(axis.x(-27), closeTo(DayAxis.inset, 1e-9));
    expect(axis.x(0), closeTo(_width - DayAxis.inset, 1e-9));
    expect(axis.dayAt(axis.x(-11)), closeTo(-11, 1e-9));
  });

  test('a break takes the room of a fold, and is found again', () {
    final data = _data(_twice(), Timeframe.all);
    final axis = data.scene(null).axis(_width);
    final (start, end) = axis.breaks.single;

    expect(axis.x(end) - axis.x(start), closeTo(66, 1e-6));
    expect(axis.x(-349), closeTo(DayAxis.inset, 1e-6));
    for (final day in [-349.0, -300.0, start, start + 40, end, -12.0, 0.0]) {
      expect(axis.dayAt(axis.x(day)), closeTo(day, 1e-6), reason: '$day');
    }
  });

  test('the zoom starts and ends where the timeframes are, without a jump', () {
    for (final entries in [days(400, ago: 0), _twice()]) {
      final a = _data(entries, Timeframe.weeks4).scene(null);
      final b = _data(entries, Timeframe.all).scene(null);
      for (final day in [-200.0, -20.0, 0.0]) {
        expect(
          _blend(a, b, 0).axis.x(day),
          closeTo(a.axis(_width).x(day), 1e-6),
        );
        expect(
          _blend(a, b, 1 - 1e-9).axis.x(day),
          closeTo(b.axis(_width).x(day), 1e-3),
        );
      }
      // Today is in both and does not move at all.
      for (final t in [0.2, 0.5, 0.8]) {
        expect(_blend(a, b, t).axis.x(0), closeTo(b.axis(_width).x(0), 1e-6));
      }
    }
  });

  test('the line and the chosen point move in small steps', () {
    final entries = days(400, ago: 0);
    final a = _data(entries, Timeframe.weeks4).scene(null);
    final b = _data(entries, Timeframe.months6).scene(null);
    double kgAt(WeightBlend blend, double day) => blend
        .lines()
        .single
        .reduce((p, q) => (q.$1 - day).abs() < (p.$1 - day).abs() ? q : p)
        .$2;

    var before = _blend(a, b, 0);
    for (var i = 1; i <= 100; i++) {
      final now = _blend(a, b, i / 100);
      expect((now.marker.$1 - before.marker.$1).abs(), lessThan(0.3));
      expect((now.marker.$2 - before.marker.$2).abs(), lessThan(0.05));
      expect((kgAt(now, -9) - kgAt(before, -9)).abs(), lessThan(0.08));
      expect((now.dotRadius - before.dotRadius).abs(), lessThan(0.1));
      before = now;
    }
  });

  test('a way that is cut short goes on from there', () {
    final entries = days(400, ago: 0);
    final a = _data(entries, Timeframe.weeks4).scene(null);
    final b = _data(entries, Timeframe.all).scene(null);
    final cut = _blend(a, b, 0.4);
    final next = _blend(cut.freeze(), a, 0);

    for (final day in [-60.0, -10.0, 0.0]) {
      expect(next.axis.x(day), closeTo(cut.axis.x(day), 1e-6));
    }
    expect(next.low, cut.low);
    expect(next.lineWidth, cut.lineWidth);
    expect(next.marker.$1, closeTo(cut.marker.$1, 1e-6));
    expect(next.marker.$2, closeTo(cut.marker.$2, 0.02));
    expect(_blend(a, b, 1).freeze(), same(b));
  });

  test('averages lie on the line, which never goes beyond them', () {
    final data = _data(days(180, ago: 0), Timeframe.months6);
    final scene = data.scene(null);
    final line = _blend(scene, scene, 1).lines().single;
    final kg = [for (final point in data.points) point.kg];

    for (final (_, value) in line) {
      expect(value, greaterThan(kg.reduce((a, b) => a < b ? a : b) - 1e-9));
      expect(value, lessThan(kg.reduce((a, b) => a > b ? a : b) + 1e-9));
    }
  });

  test('a new day comes out of the line', () {
    final old = _data(days(20, ago: 1), Timeframe.weeks4).scene(null);
    final now = _data([
      ...days(20, ago: 1),
      BodyWeightEntry(date: DateTime(2026, 12, 22), kg: 80),
    ], Timeframe.weeks4).scene(null);

    expect(_blend(old, now, 0).dots.last, (0, 78.4));
    expect(_blend(old, now, 1).dots.last, (0, 80));
  });

  test('only scenes with the same breaks turn into each other', () {
    final whole = _data(days(400, ago: 0), Timeframe.all).scene(null);
    final broken = _data(_twice(), Timeframe.all).scene(null);

    expect(broken.fits(whole), isFalse);
    expect(broken.fits(_data(_twice(), Timeframe.days7).scene(null)), isTrue);
  });

  test('a few hundred grams are no mountain', () {
    final height = WeightHeight(78, 78.2, top: 0, bottom: 300);

    expect(height.y(78) - height.y(78.2), closeTo(44, 1e-9));
    expect(height.y(78.1), closeTo(150, 1e-9));
    final tall = WeightHeight(70, 80, top: 0, bottom: 300);
    expect((tall.y(80), tall.y(70)), (0, 300));
  });

  test('one entry stands at the right', () {
    final data = _data(days(1, ago: 0), Timeframe.weeks4);
    final scene = data.scene(null);
    final blend = _blend(scene, scene, 1);

    expect(blend.lines().single, [(0, 78.4)]);
    expect(blend.axis.x(0), closeTo(_width - DayAxis.inset, 1e-9));
    expect(data.unit, WeightUnit.kg);
  });
}
