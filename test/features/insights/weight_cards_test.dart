import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/features/insights/weight_cards.dart';
import 'package:zenith/features/insights/weight_graphs.dart';
import 'package:zenith/ui/training.dart';

import '../../helpers/redesign_checks.dart';
import 'insights_harness.dart';

void main() {
  testWidgets('shows the ruler with all earlier entries', (tester) async {
    final data = read();

    await pumpCard(tester, WeightCard(data: data, onTap: () {}));

    final ruler = tester.widget<ZRuler>(find.byType(ZRuler));
    expect(ruler.value, 78.4);
    expect(ruler.earlier, hasLength(data.weight.entries.length - 1));
    expect(ruler.onChanged, isNull);
    expect(find.text('78.4 kg'), findsOneWidget);
    expect(find.text('+0.3 kg in 7 days'), findsOneWidget);
    await expectAccessibleTargets(tester);
  });

  testWidgets('shows it in pounds', (tester) async {
    final stores = sampleStores();
    await useLb(stores);

    await pumpCard(
      tester,
      WeightCard(data: read(Timeframe.days7, stores), onTap: () {}),
    );

    expect(tester.widget<ZRuler>(find.byType(ZRuler)).grid.step, 0.1);
    expect(find.text('172.8 lb'), findsOneWidget);
  });

  testWidgets('shows a ruler over 4 weeks and a line over 6 months', (
    tester,
  ) async {
    await pumpCard(
      tester,
      WeightTile(data: read(Timeframe.weeks4), onTap: () {}),
    );
    expect(find.byType(SmallRuler), findsOneWidget);
    expect(find.text('+0.7 kg in 4 weeks'), findsOneWidget);

    await pumpCard(
      tester,
      WeightTile(data: read(Timeframe.months6), onTap: () {}),
    );
    expect(find.byType(WeightLine), findsOneWidget);
    expect(find.text('+1.6 kg since October'), findsOneWidget);
  });

  testWidgets('shows only the title without an entry', (tester) async {
    final sample = sampleStores();
    final insights = FakeInsights(sample.insights)..noBodyWeight = true;
    final data = read(Timeframe.weeks4, withInsights(sample, insights));
    var taps = 0;

    await pumpCard(tester, WeightRow(data: data, onTap: () => taps++));
    await tester.tap(find.text('Body weight'));
    expect(taps, 1);
    expect(find.textContaining('kg'), findsNothing);

    await pumpCard(tester, WeightTile(data: data, onTap: () {}));
    expect(find.byType(SmallRuler), findsNothing);
  });

  testWidgets('has no change with a single entry', (tester) async {
    final stores = sampleStores(SampleVariant.empty);
    await stores.profile.saveBodyWeight(78.4);

    await pumpCard(
      tester,
      WeightCard(data: read(Timeframe.days7, stores), onTap: () {}),
    );

    expect(find.text('78.4 kg'), findsOneWidget);
    expect(find.textContaining(' in '), findsNothing);
  });

  testWidgets('All draws every entry and names the first year', (tester) async {
    final data = read(Timeframe.all);

    await pumpCard(tester, WeightTile(data: data, onTap: () {}));

    final line = tester.widget<WeightHistoryLine>(
      find.byType(WeightHistoryLine),
    );
    expect(line.values, hasLength(data.weight.entries.length));
    expect(line.days.first, 0);
    expect(line.first, endsWith(' kg'));
    expect(find.textContaining('since '), findsOneWidget);
  });
}
