import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/features/insights/weight_graphs.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/theme/zenith_tokens.dart';

import '../../helpers/dark.dart';
import '../../helpers/redesign_checks.dart';
import 'insights_harness.dart';

Finder _paintIn(Type type) =>
    find.descendant(of: find.byType(type), matching: find.byType(CustomPaint));

void main() {
  testWidgets('draws the small ruler as high as its labels', (tester) async {
    await pumpCard(
      tester,
      const SmallRuler(value: 78.4, earlier: [76.8, 77.9]),
    );
    expect(tester.getSize(_paintIn(SmallRuler)).height, 66);
    expect(_paintIn(SmallRuler), paints..rrect());

    await pumpCard(
      tester,
      const SmallRuler(value: 78.4, earlier: []),
      textScale: 2,
    );
    expect(tester.getSize(_paintIn(SmallRuler)).height, 82);
  });

  testWidgets('draws a line through the entries with a dot', (tester) async {
    for (final values in [
      [76.8, 77.2, 78.4],
      [78.4],
      [78.4, 78.4],
    ]) {
      await pumpCard(
        tester,
        WeightLine(
          days: [for (var i = 0; i < values.length; i++) i * 7],
          values: values,
        ),
      );

      expect(_paintIn(WeightLine), paints..circle(radius: 6));
    }
    await pumpCard(tester, const WeightLine(days: [], values: []));

    expect(_paintIn(WeightLine), paintsNothing);
  });

  testWidgets('draws the history with its first weight', (tester) async {
    await pumpCard(
      tester,
      const WeightHistoryLine(
        days: [0, 10, 40],
        values: [70, 72, 71],
        first: '70.0 kg',
      ),
    );

    // The first dot, the one between and the last.
    expect(
      _paintIn(WeightHistoryLine),
      paints
        ..path()
        ..circle(radius: 2.6)
        ..circle(radius: 4)
        ..circle(radius: 6)
        ..paragraph(),
    );
  });

  test('places entries by time, without dots beyond 40', () {
    WeightHistoryPainter painter(int count) => WeightHistoryPainter(
      days: [0, 1, for (var i = 2; i < count; i++) i * 10],
      values: [for (var i = 0; i < count; i++) 70.0 + i % 2],
      first: '70.0 kg',
      colors: ZColors.light,
      tones: ChartTones.light,
      scaler: TextScaler.noScaling,
    );

    final at = painter(3).points(146);
    expect((at.first.dx, at.last.dx), (4, 140));
    expect(at[1].dx, closeTo(10.8, 0.01));
    expect((at.first.dy, at[1].dy), (48, 6));
    expect(painter(40).hasDots, isTrue);
    expect(painter(41).hasDots, isFalse);
  });

  test('keeps the first weight below the line', () {
    double top(List<double> values) {
      final painter = WeightHistoryPainter(
        days: const [0, 10, 20, 100],
        values: values,
        first: '84.0 kg',
        colors: ZColors.light,
        tones: ChartTones.light,
        scaler: TextScaler.noScaling,
      );
      // Points at 4, 24, 44 and 204, the weight ends at 42 + 2.
      return painter.labelTop(painter.points(210), 42);
    }

    // A rising line leaves it at the first dot.
    expect(top([70, 71, 72, 84]), 48 + 7);
    // A falling line pushes it down, but only as far as they share the width.
    expect(top([84, 80, 77, 70]), closeTo(6 + 21 + 7, 0.01));
    // Also a part of the line that only starts above it.
    expect(top([84, 84, 84, 70]), closeTo(6 + 7, 0.01));

    double steep({Set<int> breaks = const {}}) {
      final painter = WeightHistoryPainter(
        days: const [0, 100],
        values: const [84, 70],
        breaks: breaks,
        first: '84.0 kg',
        colors: ZColors.light,
        tones: ChartTones.light,
        scaler: TextScaler.noScaling,
      );
      return painter.labelTop(painter.points(210), 102);
    }

    expect(steep(), closeTo(6 + 21 + 7, 0.01));
    // Nothing is drawn in a gap.
    expect(steep(breaks: {0}), 6 + 7);
  });

  testWidgets('leaves a gap at a long time without an entry', (tester) async {
    // Two entries, a break, and one more.
    bool gap(String method, List<Object?> arguments) {
      final path = arguments.first! as Path;
      final parts = [
        for (final part in path.computeMetrics())
          part.extractPath(0, part.length).getBounds(),
      ];
      return parts.first.right < 30;
    }

    await pumpCard(
      tester,
      const WeightHistoryLine(
        days: [0, 10, 200],
        values: [70, 72, 71],
        breaks: {1},
        first: '70.0 kg',
      ),
    );
    expect(
      _paintIn(WeightHistoryLine),
      paints..something(
        (method, arguments) => method == #drawPath && gap('$method', arguments),
      ),
    );

    await pumpCard(
      tester,
      const WeightLine(days: [0, 10, 200], values: [70, 72, 71], breaks: {1}),
    );
    expect(
      _paintIn(WeightLine),
      paints..something(
        (method, arguments) => method == #drawPath && gap('$method', arguments),
      ),
    );
  });

  testWidgets('dots and lines are light on dark steel', (tester) async {
    for (final graph in const [
      SmallRuler(value: 78.4, earlier: [78, 78.2]),
      WeightLine(days: [0, 9], values: [78, 78.4]),
      WeightHistoryLine(days: [0, 9], values: [78, 78.4], first: '78.0 kg'),
    ]) {
      await pumpZ(tester, inDark(graph));

      expect(
        _paintIn(graph.runtimeType),
        paints..something(
          (method, arguments) => arguments.whereType<Paint>().any(
            (paint) =>
                paint.color.withValues(alpha: 1).toARGB32() ==
                ChartTones.dark.bar.toARGB32(),
          ),
        ),
      );
    }
  });
}
