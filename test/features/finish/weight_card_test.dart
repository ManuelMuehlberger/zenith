import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/insights.dart';

import 'finish_harness.dart';

void main() {
  testWidgets('adds the weight of today with the workout', (tester) async {
    final page = await Finishing.pump(tester);

    await page.tap('Body weight, add');
    await page.tap('Less');
    await page.tap('Save');
    expect(find.text('78.3 kg'), findsOneWidget);
    expect(
      page.stores.insights.bodyWeight(Timeframe.weeks4).entries.last.kg,
      78.4,
      reason: 'saved with Done only',
    );

    await page.tap('Done');

    final latest = page.stores.insights
        .bodyWeight(Timeframe.weeks4)
        .entries
        .last;
    expect((latest.kg, latest.date.day), (78.3, 22));
  });

  testWidgets('shows the weight already stored today', (tester) async {
    await Finishing.pump(
      tester,
      prepare: (stores) => stores.profile.saveBodyWeight(80),
    );

    expect(
      find.bySemanticsLabel('Body weight, 80.0 kg, change'),
      findsOneWidget,
    );
  });
}
