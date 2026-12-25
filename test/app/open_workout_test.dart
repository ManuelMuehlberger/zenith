import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/open_workout.dart';
import 'package:zenith/dev/sample_session_store.dart';

import '../helpers/redesign_checks.dart';
import 'running_shell_harness.dart';

const _start = Key('start');

void main() {
  for (final (last, minutes) in [
    (const Duration(minutes: 90), 30),
    (const Duration(minutes: 5), 120),
  ]) {
    testWidgets('finishing ${last.inMinutes} min after a set takes '
        '$minutes min', (tester) async {
      final stores = standing();
      age(stores, startedBefore: const Duration(hours: 2), loggedBefore: last);

      await finishOpenWorkout(stores);

      expect(stores.history.workouts.first.minutes, minutes);
      expect(stores.session.current, isNull);
    });
  }

  testWidgets('finishing ends with the last set of the live card', (
    tester,
  ) async {
    final stores = standing();
    void lastSet(Duration before) => age(
      stores,
      startedBefore: const Duration(hours: 3),
      loggedBefore: before,
    );
    lastSet(const Duration(minutes: 150));
    (stores.session as SampleSessionStore).whenCatchingUp = () =>
        lastSet(const Duration(minutes: 90));

    await finishOpenWorkout(stores);

    expect(stores.history.workouts.first.minutes, 90);
  });

  testWidgets('asks before another workout starts, and once more', (
    tester,
  ) async {
    final stores = standing();
    await pumpZ(tester, const SizedBox(key: _start), stores: stores);

    final choice = askBeforeStarting(
      tester.element(find.byKey(_start)),
      stores.session.current!,
    );
    await tester.pumpAndSettle();
    expect(find.text('Push day is still open'), findsOneWidget);
    expect(find.text('Finish and start new'), findsOneWidget);
    await expectAccessibleTargets(tester);
    await tester.tap(find.text('Discard and start new'));
    await tester.pumpAndSettle();
    expect(find.text('Discard 5 logged sets?'), findsOneWidget);
    await tester.tap(find.text('Discard workout'));
    await tester.pumpAndSettle();

    expect(await choice, OpenWorkoutChoice.discard);
  });

  testWidgets('discarding is red, also when it asks again', (tester) async {
    final stores = standing();
    await pumpZ(tester, const SizedBox(key: _start), stores: stores);
    unawaited(
      askBeforeStarting(
        tester.element(find.byKey(_start)),
        stores.session.current!,
      ),
    );
    await tester.pumpAndSettle();

    expectDiscardButton(tester, 'Discard and start new');
    await tester.tap(find.text('Discard and start new'));
    await tester.pumpAndSettle();

    expectDiscardButton(tester, 'Discard workout');
  });
}
