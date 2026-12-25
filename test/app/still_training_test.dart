import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/routes.dart';
import 'package:zenith/app/still_training.dart';
import 'package:zenith/features/finish/finish_page.dart';

import 'running_shell_harness.dart';

void main() {
  testWidgets('knows when the finish page is on top', (tester) async {
    await pumpShell(tester);
    final context = tester.element(find.byType(Scaffold).first);
    expect(isFinishing(context), isFalse);

    Routes.finishWorkout(context, minutes: 7).ignore();
    await tester.pumpAndSettle();

    expect(isFinishing(context), isTrue);
    expect(tester.widget<FinishPage>(find.byType(FinishPage)).minutes, 7);
  });

  testWidgets('a finished workout needs no answer anymore', (tester) async {
    final stores = await pumpShell(tester);
    final context = tester.element(find.byType(Scaffold).first);

    askStillTraining(context, stores, stores.now()).ignore();
    await tester.pumpAndSettle();
    await stores.session.discard();
    await tester.tap(find.text('Keep going'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(stores.session.current, isNull);
  });
}
