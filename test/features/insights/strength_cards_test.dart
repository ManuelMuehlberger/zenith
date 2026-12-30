import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/domain/strength_rings.dart';
import 'package:zenith/features/insights/insights_data.dart';
import 'package:zenith/features/insights/strength_cards.dart';
import 'package:zenith/ui/charts.dart';

import '../../helpers/rings.dart';
import 'insights_harness.dart';

void main() {
  InsightsData week(StrengthRings rings, [DateTime? now]) {
    final stores = sampleStores(SampleVariant.full, now);
    final insights = FakeInsights(stores.insights)..ringsShown = rings;
    return read(Timeframe.days7, withInsights(stores, insights));
  }

  for (final (name, rings, value, note) in [
    ('stronger', ringWeek(RingWeek.full), '+1%', 'stronger'),
    ('weaker', ringWeek(RingWeek.afterBreak), '−7%', 'weaker'),
    ('the first week', ringFirstWeek(), 'Your start', 'more rings to come'),
    ('only new exercises', ringsOnlyNew(), 'New', 'nothing to compare yet'),
    ('no weights', ringsWithoutWeight(), 'Trained', 'without weight'),
  ]) {
    testWidgets('says $name below the rings', (tester) async {
      await pumpCard(tester, StrengthTile(data: week(rings), onTap: () {}));

      expect(find.text(value), findsOneWidget);
      expect(find.text(note), findsOneWidget);
      expect(find.byType(CustomPaint), findsWidgets);
      expect(find.byType(ZLine), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('keeps only the dot of a great jump', (tester) async {
    await pumpCard(
      tester,
      StrengthTile(data: week(ringWeek(RingWeek.jump)), onTap: () {}),
      width: 320,
    );

    final painter = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((paint) => paint.painter)
        .whereType<RingPainter>()
        .single;
    expect(painter.scene.marks.map((m) => m.dot), [RingDot.greatJump]);
  });

  testWidgets('draws the line of 4 weeks', (tester) async {
    await pumpCard(
      tester,
      StrengthTile(data: read(Timeframe.weeks4), onTap: () {}),
    );

    expect(find.text('+13%'), findsOneWidget);
    expect(find.text('in 4 weeks'), findsOneWidget);
    expect(find.byType(ZLine), findsOneWidget);
  });

  testWidgets('names the biggest gain of 6 months', (tester) async {
    await pumpCard(
      tester,
      StrengthMonthsCard(data: read(Timeframe.months6), onTap: () {}),
    );

    expect(find.text('+68%'), findsOneWidget);
    expect(find.text('since August'), findsOneWidget);
    // The month stands alone, without a year.
    expect(find.textContaining('August 2026'), findsNothing);
    // One exercise is named in kg.
    expect(find.text('Face pull +15 kg'), findsOneWidget);
  });

  testWidgets('says when nothing was repeated yet', (tester) async {
    final data = read(Timeframe.days7, sampleStores(SampleVariant.firstWeek));

    await pumpCard(tester, StrengthMonthsCard(data: data, onTap: () {}));

    expect(find.text('Not yet'), findsOneWidget);
    expect(find.text('Repeat an exercise first'), findsOneWidget);
    expect(find.byType(ZLine), findsNothing);
  });

  testWidgets('says when nothing was trained', (tester) async {
    final data = week(ringsUntrained(), DateTime(2027, 3, 1));

    await pumpCard(tester, StrengthTile(data: data, onTap: () {}));

    expect(find.text('On pause'), findsOneWidget);
    expect(find.textContaining(RegExp(r'^Last on \d+ \w+')), findsOneWidget);
    expect(find.text('Same'), findsNothing);
  });

  testWidgets('names the day of the last lift after a break', (tester) async {
    final stores = sampleStores(SampleVariant.full, DateTime(2027, 4, 22, 18));

    for (final card in [
      StrengthTile(data: read(Timeframe.weeks4, stores), onTap: () {}),
      StrengthTile(data: read(Timeframe.days7, stores), onTap: () {}),
    ]) {
      await pumpCard(tester, card);

      expect(find.text('On pause'), findsOneWidget);
      expect(find.text('Last on 21 December 2026'), findsOneWidget);
      expect(find.byType(ZLine), findsNothing);
    }
  });

  testWidgets('draws the line of the last 6 months only', (tester) async {
    final stores = sampleStores(SampleVariant.full, DateTime(2027, 3, 1, 18));
    final data = read(Timeframe.months6, stores);

    await pumpCard(tester, StrengthMonthsCard(data: data, onTap: () {}));

    final line = tester.widget<ZLine>(find.byType(ZLine));
    expect(line.points.first.date, DateTime(2026, 8, 31));
  });

  testWidgets('hands the workouts to the line, which folds', (tester) async {
    final data = read(Timeframe.months6);
    await pumpCard(tester, StrengthMonthsCard(data: data, onTap: () {}));

    expect(
      tester.widget<ZLine>(find.byType(ZLine)).trained,
      data.strength.trained,
    );
    expect(data.strength.trained, isNotEmpty);
  });
}
