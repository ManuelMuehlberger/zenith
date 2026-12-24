import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/features/insights/strength_all_card.dart';
import 'package:zenith/ui/charts.dart';

import 'insights_harness.dart';

void main() {
  testWidgets('shows the gain and the curve since the first workout', (
    tester,
  ) async {
    final data = read(Timeframe.all);
    var opened = false;
    await pumpCard(
      tester,
      StrengthAllCard(data: data, onTap: () => opened = true),
    );

    expect(find.text('since August 2026'), findsOneWidget);
    expect(find.text('Biggest gain'), findsOneWidget);
    final line = tester.widget<ZLine>(find.byType(ZLine));
    expect(line.points, data.strength.together);

    await tester.tap(find.text('Strength'));
    expect(opened, isTrue);
  });

  testWidgets('has no gain before an exercise was repeated', (tester) async {
    await pumpCard(
      tester,
      StrengthAllCard(
        data: read(Timeframe.all, await oneWorkout()),
        onTap: () {},
      ),
    );

    expect(find.text('Not yet'), findsOneWidget);
    expect(find.text('repeat an exercise first'), findsOneWidget);
    expect(find.byType(ZLine), findsNothing);
  });
}
