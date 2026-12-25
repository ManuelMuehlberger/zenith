import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/features/insights/strength_cards.dart';
import 'package:zenith/ui/charts.dart';

import 'insights_harness.dart';

void main() {
  testWidgets('names the largest step of 7 days', (tester) async {
    await pumpCard(tester, StrengthTile(data: read(), onTap: () {}));

    expect(find.text('+3%'), findsOneWidget);
    expect(find.text('Lat pulldown +2.5 kg'), findsOneWidget);
    expect(find.byType(ZLine), findsNothing);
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
    for (final card in [
      StrengthTile(data: data, onTap: () {}),
      StrengthMonthsCard(data: data, onTap: () {}),
    ]) {
      await pumpCard(tester, card);

      expect(find.text('Not yet'), findsOneWidget);
      expect(find.text('Repeat an exercise first'), findsOneWidget);
      expect(find.byType(ZLine), findsNothing);
    }
  });

  testWidgets('says when nothing was trained', (tester) async {
    final stores = sampleStores(SampleVariant.full, DateTime(2027, 3, 1));

    await pumpCard(
      tester,
      StrengthTile(data: read(Timeframe.days7, stores), onTap: () {}),
    );

    expect(find.text('Same'), findsOneWidget);
    expect(find.text('Not trained lately'), findsOneWidget);
  });

  testWidgets('draws the line of the last 6 months only', (tester) async {
    final stores = sampleStores(SampleVariant.full, DateTime(2027, 3, 1, 18));
    final data = read(Timeframe.months6, stores);

    await pumpCard(tester, StrengthMonthsCard(data: data, onTap: () {}));

    final line = tester.widget<ZLine>(find.byType(ZLine));
    expect(line.points.first.date, DateTime(2026, 8, 31));
  });
}
