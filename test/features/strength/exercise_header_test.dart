import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/domain/insights.dart';
import 'package:zenith/features/strength/exercise_header.dart';

import '../../helpers/redesign_checks.dart';

void main() {
  testWidgets('has the name as a button to the other lifts', (tester) async {
    var taps = 0;
    await pumpZ(
      tester,
      ExerciseHeader(
        name: 'Bench press',
        frame: Timeframe.days7,
        onChoose: () => taps++,
        onFrame: (_) {},
      ),
    );

    await tester.tap(find.bySemanticsLabel('Choose another lift'));

    expect(taps, 1);
    expect(find.bySemanticsLabel('Back'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Timeframe, now 7 days. Change it'),
      findsOneWidget,
    );
    await expectAccessibleTargets(tester);
  });
}
