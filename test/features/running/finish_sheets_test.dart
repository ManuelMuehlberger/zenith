import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/routes.dart';
import 'package:zenith/app/running_route.dart';
import 'package:zenith/dev/sample_session_store.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/features/finish/finish_page.dart';
import 'package:zenith/features/running/running_workout_page.dart';

import '../../helpers/redesign_checks.dart';
import 'running_harness.dart';

void main() {
  testWidgets('asks while sets are left, then finishes', (tester) async {
    final page = await Running.pump(tester);

    await page.tap('Finish');
    expect(find.text('8 sets left'), findsOneWidget);
    await expectAccessibleTargets(tester);
    await page.tap('Keep going');
    expect(find.text('8 sets left'), findsNothing);

    await page.tap('Finish');
    await page.tap('Finish workout');
    expect(find.byType(FinishPage), findsOneWidget);
    expect(page.stores.session.current, isNotNull);
  });

  testWidgets('discarding logged sets asks once more', (tester) async {
    final page = await Running.pump(tester);
    await page.tap('Finish');
    expectDiscardButton(tester, 'Discard workout');
    await page.tap('Discard workout');

    expect(find.text('Discard 5 logged sets?'), findsOneWidget);
    expect(page.stores.session.current, isNotNull);
    expectDiscardButton(tester, 'Discard workout');
    await page.tap('Discard workout');

    expect(page.stores.session.current, isNull);
  });

  testWidgets('goes Home also when the store is slow to discard', (
    tester,
  ) async {
    final page = await Running.pump(tester);
    (page.stores.session as SampleSessionStore).discardTakes = const Duration(
      milliseconds: 300,
    );
    unawaited(
      Routes.runningWorkout(tester.element(find.byType(RunningWorkoutPage))),
    );
    await tester.pumpAndSettle();
    expect(RunningWorkoutRoute.isOpen, isTrue);
    await page.tap('Finish');
    await page.tap('Discard workout');
    await page.tap('Discard workout');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    expect(page.stores.session.current, isNull);
    expect(RunningWorkoutRoute.isOpen, isFalse);
  });

  testWidgets('without a logged set it offers to discard or go on', (
    tester,
  ) async {
    final page = await Running.pump(
      tester,
      variant: SampleVariant.full,
      prepare: (stores) => stores.session.startEmpty(),
    );

    await page.tap('Finish');
    expect(find.text('No sets logged yet'), findsOneWidget);
    expect(find.text('Finish workout'), findsNothing);
    expectDiscardButton(tester, 'Discard workout');
    await page.tap('Discard workout');

    expect(page.stores.session.current, isNull);
  });

  testWidgets('goes straight on when every set is logged', (tester) async {
    final page = await Running.pump(tester);
    while (find.textContaining('Log set').evaluate().isNotEmpty) {
      await page.tap(tester.widget<Text>(find.textContaining('Log set')).data!);
      page.stores.session.skipRest();
      await tester.pumpAndSettle();
    }

    await page.tap('Finish workout');

    expect(find.byType(FinishPage), findsOneWidget);
  });
}
