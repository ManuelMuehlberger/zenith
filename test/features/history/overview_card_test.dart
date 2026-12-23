import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/features/history/overview_card.dart';

import '../../helpers/redesign_checks.dart';
import 'history_harness.dart';

void main() {
  for (final scale in [1.0, 2.0]) {
    testWidgets('shows the three figures at text scale $scale', (tester) async {
      var taps = 0;
      await pumpCard(
        tester,
        OverviewCard(
          sampleStores().insights.workoutTime(),
          onTap: () => taps++,
        ),
        textScale: scale,
        width: 360,
      );

      expect(find.text('51'), findsOneWidget);
      expect(find.text('2.8'), findsOneWidget);
      expect(find.text('min average'), findsOneWidget);
      await tap(tester, RegExp('Workout time'));
      expect(taps, 1);
      expect(tester.takeException(), isNull);
      await expectAccessibleTargets(tester);
    });
  }
}
