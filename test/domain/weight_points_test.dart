import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/breaks.dart';
import 'package:zenith/domain/calendar.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/weight_points.dart';

final _today = DateTime(2026, 12, 25);

BodyWeightEntry _on(DateTime day, [double kg = 78]) =>
    BodyWeightEntry(date: day, kg: kg);

/// One entry each [every] days, the last one [ago] days back.
List<BodyWeightEntry> _row(int count, {int every = 1, int ago = 0}) => [
  for (var i = count - 1; i >= 0; i--)
    _on(DateTime(2026, 12, 25 - ago - i * every)),
];

List<TimeBreak> _breaks(List<BodyWeightEntry> entries) =>
    breaksIn([for (final entry in entries) entry.date], _today);

WeightWindow _window(List<BodyWeightEntry> entries, Timeframe frame) =>
    WeightWindow.of(
      frame,
      today: _today,
      entries: entries,
      breaks: _breaks(entries),
    );

List<WeightPoint> _points(List<BodyWeightEntry> entries, WeightStep step) =>
    weightPoints(entries, breaks: _breaks(entries), step: step, today: _today);

void main() {
  test('days up to four weeks, weeks for six months, months beyond', () {
    final entries = _row(800);

    for (final (frame, from, step) in [
      (Timeframe.days7, DateTime(2026, 12, 19), WeightStep.day),
      (Timeframe.weeks4, DateTime(2026, 11, 28), WeightStep.day),
      (Timeframe.months6, DateTime(2026, 6, 27), WeightStep.week),
      (Timeframe.all, entries.first.date, WeightStep.month),
    ]) {
      final window = _window(entries, frame);
      expect((window.from, window.to), (from, _today), reason: '$frame');
      expect(window.step, step, reason: '$frame');
    }
    expect(
      _window(_row(200, every: 7), Timeframe.all).step,
      WeightStep.quarter,
    );
    expect(_window(_row(600, every: 7), Timeframe.all).step, WeightStep.year);
  });

  test('takes two weeks where a week has less than three entries', () {
    WeightStep step(int every) =>
        _window(_row(400 ~/ every, every: every), Timeframe.months6).step;

    expect(step(2), WeightStep.week);
    expect(step(3), WeightStep.fortnight);
    expect(step(7), WeightStep.fortnight);
    // Single days stay single days.
    expect(_window(_row(50, every: 7), Timeframe.weeks4).step, WeightStep.day);
  });

  test('two weeks are always the same pair, and open four', () {
    final points = _points(_row(40, every: 5), WeightStep.fortnight);

    for (final (index, point) in points.indexed) {
      expect(point.from.weekday, DateTime.monday);
      if (index > 0) {
        expect(point.from.difference(points[index - 1].from).inHours ~/ 24, 14);
      }
    }
    final point = points[points.length - 4];
    expect(point.to.difference(point.from).inDays, 13);
    final (from, to) = daysAround(point, _today);
    expect(to.difference(from).inDays, 27);
    expect(from.isBefore(point.from) && to.isAfter(point.to), isTrue);
  });

  test('a short history starts with its first day and stays fine', () {
    final window = _window(_row(20), Timeframe.months6);

    expect(window.from, DateTime(2026, 12, 6));
    expect(window.step, WeightStep.day);
    expect(_window(_row(100), Timeframe.all).step, WeightStep.week);
  });

  test('begins after a break, not inside', () {
    final entries = [..._row(30, ago: 100), ..._row(3)];
    final window = _window(entries, Timeframe.weeks4);

    expect(window.from, DateTime(2026, 12, 23));
    expect(window.to, _today);
    expect(window.step, WeightStep.day);
  });

  test('shows the time before a break that is not over', () {
    final window = _window(_row(60, ago: 90), Timeframe.weeks4);

    expect(window.from, DateTime(2026, 12, 25 - 90 - 27));
    expect(window.to, _today);
    expect(window.step, WeightStep.day);
  });

  test('takes single days up to a break that is still running', () {
    // Daily for two months, then nothing for four.
    final entries = _row(60, ago: 120);
    final last = entries.last.date;

    for (final time in [
      _today,
      DateTime(2026, 12, 25, 0, 1),
      DateTime(2026, 12, 25, 12),
      DateTime(2026, 12, 25, 23, 59),
    ]) {
      WeightWindow at(Timeframe frame) => WeightWindow.of(
        frame,
        today: time,
        entries: entries,
        breaks: breaksIn([for (final entry in entries) entry.date], time),
      );

      for (final (frame, days, step) in [
        (Timeframe.days7, 7, WeightStep.day),
        (Timeframe.weeks4, 28, WeightStep.day),
        // What is left beside the break is two months.
        (Timeframe.months6, 62, WeightStep.week),
        (Timeframe.all, 60, WeightStep.week),
      ]) {
        final window = at(frame);
        expect(window.to, _today, reason: '$frame $time');
        expect(window.step, step, reason: '$frame $time');
        if (frame != Timeframe.all) {
          expect(
            window.from,
            frame == Timeframe.months6
                ? entries.first.date
                : daysBefore(last, days - 1),
            reason: '$frame $time',
          );
        }
      }
    }
  });

  test('keeps a break that is over out of the steps at any time', () {
    // Two weeks of days before a break of four months, and two after it.
    final entries = [..._row(14, ago: 135), ..._row(14)];
    final time = DateTime(2026, 12, 25, 21);
    final window = WeightWindow.of(
      Timeframe.months6,
      today: time,
      entries: entries,
      breaks: breaksIn([for (final entry in entries) entry.date], time),
    );

    expect((window.from, window.to), (entries.first.date, _today));
    expect(window.step, WeightStep.day);
  });

  test('goes back to the last entry when the time has none', () {
    final window = _window(_row(60, ago: 20), Timeframe.days7);

    expect(window.from, DateTime(2026, 12, 5));
  });

  test('averages by calendar week, up to today', () {
    final points = _points([
      _on(DateTime(2026, 12, 13), 77),
      _on(DateTime(2026, 12, 14), 78),
      _on(DateTime(2026, 12, 20), 79),
      _on(DateTime(2026, 12, 22), 80),
    ], WeightStep.week);

    expect([for (final point in points) point.kg], [77, 78.5, 80]);
    expect(points[1].from, DateTime(2026, 12, 14));
    expect(points[1].to, DateTime(2026, 12, 20));
    expect(points[1].age(_today), 8);
    expect(points[2].to, _today);
  });

  test('averages by month, quarter and year', () {
    final entries = [
      _on(DateTime(2026, 2, 28), 70),
      _on(DateTime(2026, 3), 72),
      _on(DateTime(2026, 3, 31), 74),
      _on(DateTime(2026, 4), 80),
    ];

    expect(_points(entries, WeightStep.month).map((p) => p.kg), [70, 73, 80]);
    expect(_points(entries, WeightStep.quarter).map((p) => p.kg), [72, 80]);
    final year = _points(entries, WeightStep.year).single;
    expect((year.from, year.to), (DateTime(2026), _today));
    expect(_points(entries, WeightStep.day), hasLength(4));
  });

  test('no average goes over a break', () {
    final entries = [
      _on(DateTime(2026, 1, 5), 70),
      _on(DateTime(2026, 1, 12), 70),
      _on(DateTime(2026, 1, 19), 70),
      _on(DateTime(2026, 10, 5), 90),
      _on(DateTime(2026, 10, 12), 90),
    ];

    expect(_points(entries, WeightStep.year).map((p) => p.kg), [70, 90]);
  });

  test('opens the days behind an average', () {
    WeightPoint point(WeightStep step, DateTime from, DateTime to) =>
        WeightPoint(
          step: step,
          from: from,
          to: to,
          first: from,
          last: to,
          kg: 78,
        );

    // Four weeks around a week, and never beyond today.
    expect(
      daysAround(
        point(WeightStep.week, DateTime(2026, 9, 7), DateTime(2026, 9, 13)),
        _today,
      ),
      (DateTime(2026, 8, 27), DateTime(2026, 9, 23)),
    );
    expect(
      daysAround(
        point(WeightStep.week, DateTime(2026, 12, 21), _today),
        _today,
      ),
      (DateTime(2026, 11, 28), _today),
    );
    expect(
      daysAround(
        point(WeightStep.month, DateTime(2026, 9), DateTime(2026, 9, 30)),
        _today,
      ),
      (DateTime(2026, 9), DateTime(2026, 9, 30)),
    );
  });
}
