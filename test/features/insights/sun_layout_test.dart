import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/insights/sun_layout.dart';

import 'sun_fixtures.dart';

void main() {
  test('sun and mountain grow with the history', () {
    final week = SunLayout(lifetime(DateTime(2026, 12, 16)), 366);
    final years = SunLayout(lifetime(DateTime(2025, 1, 6)), 366);

    // One month: a ring of 24 around the middle.
    expect(week.rings, hasLength(1));
    expect(week.core, closeTo(34 + 20 * exp(-1 / 3) - 2.5, 1e-9));
    expect(week.radius, closeTo(34 + 20 * exp(-1 / 3) + 24, 1e-9));
    expect(years.radius, closeTo(34 + 202 * (1 - 0.7 * exp(-24 / 12)), 1e-9));

    // The hill of a week is lower than that of two years.
    double top(SunLayout layout) => layout.edgeAt(366, 3);
    expect(top(week), greaterThan(top(years)));
    expect(top(years), closeTo(264 - 150, 1));
  });

  test('a ring per period and a piece per workout', () {
    final report = lifetime(DateTime(2026, 10, 1));
    final layout = SunLayout(report, 366);

    expect(layout.rings, hasLength(3));
    for (final (index, ring) in layout.rings.indexed) {
      expect(ring.arcs, hasLength(report.periods[index].workouts));
      expect(ring.arcs.first.start, -pi / 2);
      expect(ring.arcs.last.start + ring.arcs.last.sweep, closeTo(0, 1e-9));
    }
    final edges = [for (final ring in layout.rings) ring.edge];
    expect(edges, orderedEquals([...edges]..sort()));
  });

  test('a period without a workout is a thin line', () {
    final report = lifetime(DateTime(2026, 10, 30), every: 40);
    final layout = SunLayout(report, 366);

    expect(report.periods[1].workouts, 0);
    expect(layout.rings[1].width, 1);
    expect(layout.rings[1].arcs.single.sweep, pi / 2);
  });

  test('the brightness only depends on the date', () {
    final brightness = SunLayout.brightnessOf(DateTime(2026, 5, 4));

    expect(SunLayout.brightnessOf(DateTime(2026, 5, 4, 18)), brightness);
    expect({
      for (var day = 1; day < 9; day++)
        SunLayout.brightnessOf(DateTime(2026, 5, day)),
    }, hasLength(4));
  });

  test('everything follows the width, on whole pixels', () {
    final report = lifetime(DateTime(2025, 1, 6));
    final layout = SunLayout(report, 296);

    expect(layout.height, (264 * 296 / 366).roundToDouble());
    expect(
      layout.radius,
      closeTo(SunLayout(report, 366).radius * 296 / 366, 1e-9),
    );
  });

  test('more sky pushes everything down', () {
    final report = lifetime(DateTime(2025, 1, 6));
    final plain = SunLayout(report, 366);
    final high = SunLayout(report, 366, extra: 40);

    expect(high.height, plain.height + 40);
    expect(high.centre, plain.centre + const Offset(0, 40));
    expect(high.edgeAt(366, 3), closeTo(plain.edgeAt(366, 3) + 40, 1e-9));
    expect(high.radius, plain.radius);
  });

  test('tells the sun, the sky and the mountain apart', () {
    final layout = SunLayout(lifetime(DateTime(2025, 1, 6)), 366);
    final count = layout.rings.length;

    expect(layout.onSun(const Offset(60, 120)), isTrue);
    expect(layout.ringAt(const Offset(4, 258)), 0);
    expect(layout.ringAt(const Offset(0, 40)), count - 1);
    expect(layout.inSky(const Offset(300, 40)), isTrue);
    expect(layout.onSun(const Offset(360, 250)), isFalse);
    expect(layout.inSky(const Offset(300, 200)), isFalse);
    expect(layout.periodAt(0), 0);
    expect(layout.periodAt(366), count - 1);
  });

  test('the band is the part of one period', () {
    final layout = SunLayout(lifetime(DateTime(2025, 1, 6)), 366);

    final may = layout.band(16).getBounds();
    final june = layout.band(17).getBounds();

    expect(may.bottom, layout.height);
    expect(may.right, closeTo(june.left, 2));
    expect(may.width, greaterThanOrEqualTo(5));
  });

  test('ten years are quickly laid out, one corner a pixel', () {
    final watch = Stopwatch()..start();
    final report = lifetime(DateTime(2016, 1, 4));
    final layout = SunLayout(report, 366);

    expect(report.workouts, greaterThan(1500));
    expect(layout.ridges.first.length, lessThan(370));
    expect(layout.rings, hasLength(11));
    expect(
      layout.rings.expand((ring) => ring.arcs).length,
      lessThanOrEqualTo(132),
    );
    expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
  });

  test('is empty without a workout', () {
    final layout = SunLayout(lifetime(null), 366);

    expect(layout.rings, isEmpty);
    expect(layout.ridges, isEmpty);
  });
}
