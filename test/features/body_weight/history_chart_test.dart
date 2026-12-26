import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/features/body_weight/history_chart.dart';
import 'package:zenith/features/body_weight/weight_data.dart';
import 'package:zenith/theme/palettes.dart';
import 'package:zenith/theme/zenith_tokens.dart';

import '../../helpers/redesign_checks.dart';
import 'body_weight_harness.dart';

HistoryPainter _painter(List<BodyWeightEntry> entries, {double least = 0}) =>
    HistoryPainter(
      data: WeightData.read(
        WeightBook(entries: entries).stores,
        Timeframe.weeks4,
      ),
      selected: entries.length - 1,
      colors: ZColors.light,
      tones: ChartTones.light,
      scaler: TextScaler.noScaling,
      least: least,
    );

List<int> weeks(int from, int to) => [
  for (var ago = from; ago >= to; ago -= 7) ago,
];

BodyWeightEntry weighed(int ago) =>
    BodyWeightEntry(date: DateTime(2026, 12, 22 - ago), kg: 76 + ago % 4 / 2);

void main() {
  setUpAll(loadZenithFonts);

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

  group('a long time without an entry', () {
    // Weekly, five months without, then weekly again.
    final points = [
      for (final ago in [...weeks(300, 230), ...weeks(77, 0)]) weighed(ago),
    ];

    test('is a fold between two entries', () {
      final painter = _painter(points);
      final fold = painter.folds(330).single;

      expect(points, hasLength(23));
      expect(fold.width, closeTo(46, 1e-6));
      expect(painter.x(10, 330), lessThan(fold.left));
      expect(painter.x(11, 330), greaterThan(fold.right));
      expect(painter.x(22, 330), lessThan(painter.plotWidth(330)));
      // The entries share what is left.
      expect(painter.x(1, 330) - painter.x(0, 330), closeTo(10.4, 0.1));
      for (var i = 0; i < 23; i++) {
        expect(painter.indexAt(painter.x(i, 330), 330), i);
      }
      expect(painter.indexAt(fold.center.dx - 2, 330), 10);
      expect(painter.indexAt(fold.center.dx + 2, 330), 11);
    });

    test('says how long it was, shorter where that does not fit', () {
      final label = _painter(points).breakLabels(330).single;
      expect(label.text, '5 months without an entry');
      expect(label.from, greaterThanOrEqualTo(0));
      expect(label.to, lessThanOrEqualTo(330));

      expect(_painter(points).breakLabels(150).single.text, '5 months');
    });

    test('is a fold up to today after the latest entry', () {
      final painter = _painter([
        for (final ago in weeks(500, 366)) weighed(ago),
      ]);

      expect(
        painter.folds(330).single.right,
        closeTo(painter.plotWidth(330), 1e-6),
      );
      expect(painter.indexAt(330, 330), 19);
    });

    test('is one of several, which leave room for the entries', () {
      final painter = _painter([
        for (final start in [2000, 1500, 1000, 500])
          for (final ago in weeks(start, start - 14)) weighed(ago),
      ]);

      expect(painter.folds(330), hasLength(4));
      expect(
        painter.folds(330).fold(0.0, (sum, fold) => sum + fold.width),
        closeTo(painter.plotWidth(330) * 0.45, 0.01),
      );
      final labels = painter.breakLabels(330)
        ..sort((a, b) => a.from.compareTo(b.from));
      for (var i = 1; i < labels.length; i++) {
        expect(labels[i].from, greaterThan(labels[i - 1].to));
      }
    });

    testWidgets('is drawn, and read to a screen reader', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpZ(
        tester,
        HistoryChart(
          data: WeightData.read(
            WeightBook(entries: points).stores,
            Timeframe.weeks4,
          ),
          selected: 10,
          onSelected: (_) {},
        ),
      );

      expect(
        tester
            .getSemantics(
              find.bySemanticsLabel('Past weights, drag to look back'),
            )
            .value,
        endsWith(', then 5 months without an entry'),
      );
      expect(
        find.byWidgetPredicate(
          (widget) => widget is CustomPaint && widget.painter is HistoryPainter,
        ),
        paints..path(color: ChartTones.light.foldLightShade),
      );
      semantics.dispose();

      // Entries on their own, without dots for all of them.
      final many = _painter([
        weighed(900),
        weighed(600),
        for (final ago in List.generate(200, (i) => 299 - i)) weighed(ago),
        weighed(1),
      ]);
      await tester.pumpWidget(
        Center(
          child: CustomPaint(painter: many, size: const Size(330, 146)),
        ),
      );
      expect(many.hasDots(330), isFalse);
      expect(
        find.byType(CustomPaint),
        paints
          ..circle(radius: 2.5)
          ..circle(radius: 2.5),
      );
    });
  });

  test('draws the entries of the timeframe light on dark', () {
    final data = WeightData.read(
      WeightBook(entries: days(12)).stores,
      Timeframe.weeks4,
    );
    HistoryPainter painter(ZColors colors, ChartTones tones) => HistoryPainter(
      data: data,
      selected: 11,
      colors: colors,
      tones: tones,
      scaler: TextScaler.noScaling,
    );
    final dark = painter(ZColors.dark, ChartTones.dark);

    expect(
      dark.shouldRepaint(painter(ZColors.light, ChartTones.light)),
      isTrue,
    );
    expect(
      (Canvas canvas) => dark.paint(canvas, Size(330, dark.height)),
      paints
        ..path(color: ChartTones.dark.bar)
        ..circle(color: ZColors.dark.card)
        ..circle(color: ChartTones.dark.bar),
    );
  });
}
