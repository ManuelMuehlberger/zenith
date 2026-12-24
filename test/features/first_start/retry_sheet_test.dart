import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/features/first_start/first_start_save.dart';
import 'package:zenith/features/first_start/retry_sheet.dart';

import '../../helpers/redesign_checks.dart';
import 'first_start_harness.dart';

void main() {
  testWidgets('writes all that failed and closes', (tester) async {
    final (:stores, :saved, :plans) = freshStores();
    await pumpZ(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => showRetrySheet(
            context,
            stores,
            failed: [FirstStartPart.bodyWeight, FirstStartPart.plan],
            bodyWeight: 80,
            plan: StarterPlan.upperLower,
          ),
          child: const Text('Open'),
        ),
      ),
    );
    await tap(tester, 'Open');
    expect(find.text("Couldn't save your body weight"), findsOneWidget);
    expect(find.text("Couldn't add the workouts"), findsOneWidget);
    await expectAccessibleTargets(tester);

    await tap(tester, 'Try again');

    expect(saved.writes, ['weight', 'plan']);
    expect(plans.added, StarterPlan.upperLower);
    expect(find.text('Not everything was saved'), findsNothing);
  });
}
