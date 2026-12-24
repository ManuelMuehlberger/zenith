import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/features/first_start/step_frame.dart';

import '../../helpers/redesign_checks.dart';

StepFrame _frame({String title = 'Title', VoidCallback? onBack}) => StepFrame(
  step: 2,
  title: title,
  onBack: onBack ?? () {},
  bottom: const Text('Below'),
  child: const Text('Answer'),
);

void main() {
  testWidgets('shows the step, the title and the way back', (tester) async {
    var back = 0;
    await pumpZ(tester, _frame(onBack: () => back++), stores: SampleStores());
    await tester.pumpAndSettle();

    expect(find.bySemanticsLabel('Step 2 of 5'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Back'));
    expect(back, 1);
    await expectAccessibleTargets(tester);
  });

  testWidgets('breaks a long title into lines of about one length', (
    tester,
  ) async {
    await pumpZ(
      tester,
      _frame(title: 'How do you want to start?'),
      stores: SampleStores(),
    );
    await tester.pumpAndSettle();

    final title = tester.getSize(find.text('How do you want to start?'));
    expect(title.width, lessThan(260));
    expect(title.height, greaterThan(40));
  });

  testWidgets('fits large text and stays still when asked', (tester) async {
    final frame = _frame(title: 'How often do you want to train?');
    await expectFitsLargeText(tester, frame, stores: SampleStores());
    await expectStillWhenCalm(tester, frame, stores: SampleStores());
  });
}
