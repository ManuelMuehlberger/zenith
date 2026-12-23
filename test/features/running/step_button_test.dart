import 'package:flutter_test/flutter_test.dart';
import 'package:zenith/features/running/step_button.dart';
import 'package:zenith/ui/icons.dart';

import '../../helpers/redesign_checks.dart';

void main() {
  var steps = 0;

  Future<void> pump(WidgetTester tester, {bool enabled = true}) {
    steps = 0;
    return pumpZ(
      tester,
      StepButton(
        icon: ZIcon.add,
        label: 'More',
        size: 52,
        onStep: enabled ? () => steps++ : null,
      ),
    );
  }

  testWidgets('a tap steps once, holding repeats (CH5)', (tester) async {
    await pump(tester);
    await expectAccessibleTargets(tester);
    await tester.tap(find.byType(StepButton));
    expect(steps, 1);

    final finger = await tester.startGesture(
      tester.getCenter(find.byType(StepButton)),
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 160));
    await finger.up();
    await tester.pump(const Duration(seconds: 1));

    // One from the tap, then at 400, 480, 560 and 640 ms.
    expect(steps, 5);
  });

  testWidgets('does nothing at the end of the range', (tester) async {
    await pump(tester, enabled: false);

    await tester.tap(find.byType(StepButton));

    expect(steps, 0);
  });
}
