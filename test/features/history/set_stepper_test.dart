import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/features/history/set_stepper.dart';

import '../../helpers/redesign_checks.dart';
import 'history_harness.dart';

void main() {
  testWidgets('steps both ways and repeats while held', (tester) async {
    var less = 0;
    var more = 0;
    await pumpCard(
      tester,
      SetStepper(
        value: '8',
        said: 'Set 1, 8 reps',
        width: 36,
        onLess: () => less++,
        onMore: () => more++,
      ),
    );

    await step(tester, 'Less', 'Set 1, 8 reps');
    expect(less, 1);

    final hold = await tester.startGesture(
      tester.getCenter(stepper('More', 'Set 1, 8 reps')),
    );
    await tester.pump(const Duration(seconds: 2));
    await hold.up();
    await tester.pumpAndSettle();
    expect(more, greaterThan(2));
    await expectAccessibleTargets(tester);
  });

  testWidgets('does nothing at the end of its range', (tester) async {
    var more = 0;
    await pumpCard(
      tester,
      SetStepper(
        value: '1',
        said: 'Set 1, 1 rep',
        width: 36,
        onLess: null,
        onMore: () => more++,
      ),
    );

    await tester.tap(stepper('Less', 'Set 1, 1 rep'));
    await tester.pumpAndSettle();

    expect(more, 0);
    expect(tester.takeException(), isNull);
  });
}
