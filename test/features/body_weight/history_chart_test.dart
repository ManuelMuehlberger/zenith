import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/features/body_weight/history_chart.dart';
import 'package:zenith/features/body_weight/weight_data.dart';
import 'package:zenith/theme/zenith_tokens.dart';

import 'body_weight_harness.dart';

HistoryPainter _painter(List<BodyWeightEntry> entries, {double least = 0}) =>
    HistoryPainter(
      data: WeightData.read(
        WeightBook(entries: entries).stores,
        Timeframe.weeks4,
      ),
      selected: entries.length - 1,
      colors: ZColors.light,
      scaler: TextScaler.noScaling,
      least: least,
    );

void main() {
  test('spaces the entries evenly, left of the labels', () {
    final painter = _painter(days(12));

    expect(painter.plotWidth(330), closeTo(285.8, 0.5));
    expect(painter.x(0, 330), closeTo(11.9, 0.1));
    expect(painter.indexAt(-5, 330), 0);
    expect(painter.indexAt(330, 330), 11);
  });

  test('puts the lowest at the bottom and one entry in the middle', () {
    final painter = _painter(days(7));

    expect(painter.y(78.4), 12);
    expect(painter.y(77.8), closeTo(116, 1e-6));
    expect(_painter(days(1)).y(78.4), 64);
  });

  test('grows with the room it gets', () {
    final painter = _painter(days(7), least: 300);

    expect(painter.height, 300);
    // 0.6 kg are not stretched over the whole height.
    expect(painter.y(77.8) - painter.y(78.4), closeTo(0.6 * 220, 1e-6));
    expect(painter.y(78.4) - 12, closeTo(270 - painter.y(77.8), 1e-6));
    expect(painter.gridValues, [78]);

    final wide = _painter([
      BodyWeightEntry(date: DateTime(2026, 11), kg: 74),
      BodyWeightEntry(date: DateTime(2026, 12), kg: 78),
    ], least: 300);
    expect(wide.y(78), 12);
    expect(wide.y(74), 270);
    expect(painter.shouldRepaint(_painter(days(7))), isTrue);
  });

  test('has grid lines at whole numbers, a few of them at most', () {
    final wide = _painter([
      BodyWeightEntry(date: DateTime(2026, 10), kg: 70.5),
      BodyWeightEntry(date: DateTime(2026, 11), kg: 90),
    ]);

    expect(wide.gridValues, [71, 78, 85]);
    expect(_painter(days(1)).gridValues, isEmpty);
  });

  test('names three months at most', () {
    expect(_painter(days(12)).monthStarts, [0]);
    expect(_painter(days(30)).monthStarts, [0, 10]);
    expect(_painter(days(500)).monthStarts, hasLength(3));
  });

  test('leaves the dots out when they would run together', () {
    expect(_painter(days(12)).hasDots(330), isTrue);
    expect(_painter(days(500)).hasDots(330), isFalse);
  });

  testWidgets('draws one, few and many entries', (tester) async {
    for (final count in [1, 12, 500]) {
      final painter = _painter(days(count));
      await tester.pumpWidget(
        Center(
          child: CustomPaint(painter: painter, size: const Size(330, 146)),
        ),
      );
      expect(tester.takeException(), isNull);
    }
  });

  test('names years when months would pile up', () {
    final years = _painter([
      for (var i = 0; i < 30; i++)
        BodyWeightEntry(date: DateTime(2024, 6 + i), kg: 70.0 + i % 3),
    ]);

    expect(years.namesYears, isTrue);
    // The first entry and each January.
    expect(years.monthStarts, [0, 7, 19]);
    expect(_painter(days(500)).namesYears, isFalse);
  });
}
