import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/ui/surfaces.dart';

import 'finish_harness.dart';

void main() {
  testWidgets('lists every exercise with its change', (tester) async {
    await Finishing.pump(tester);

    expect(find.text('8, 8, 8, 7 reps, 62.5 kg'), findsOneWidget);
    expect(find.text('40 kg × 8'), findsOneWidget);
    final pills = tester.widgetList<ZChangePill>(find.byType(ZChangePill));
    expect((pills.first.text, pills.first.better), ('+2.5 kg', true));
    expect(pills.last.better, isFalse);
  });

  testWidgets('with large text the change stands below the name', (
    tester,
  ) async {
    await Finishing.pump(tester, textScale: 2);

    expect(find.byType(ZChangePill), findsNothing);
    expect(find.text('+2.5 kg'), findsOneWidget);
  });

  testWidgets('weight added to the body has a plus', (tester) async {
    await Finishing.pump(tester, prepare: weightedPullUps);

    expect(find.text('+12.5 kg × 8'), findsOneWidget);
  });
}
