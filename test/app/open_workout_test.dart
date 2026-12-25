import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/open_workout.dart';
import 'package:zenith/dev/sample_session_store.dart';
import 'package:zenith/domain/session.dart';

import '../helpers/redesign_checks.dart';
import 'running_shell_harness.dart';

const _start = Key('start');

void main() {
  test('asks only more than 60 minutes after the last set', () {
    final stores = standing();
    final now = stores.now();

    age(
      stores,
      startedBefore: const Duration(hours: 2),
      loggedBefore: const Duration(minutes: 59),
    );
    expect(abandonedWithSets(stores.session, now), isNull);
    age(
      stores,
      startedBefore: const Duration(hours: 2),
      loggedBefore: const Duration(minutes: 61),
    );
    expect(abandonedWithSets(stores.session, now), isTrue);
    age(stores, startedBefore: const Duration(minutes: 59));
    expect(abandonedWithSets(stores.session, now), isNull);
    age(stores, startedBefore: const Duration(minutes: 61));
    expect(abandonedWithSets(stores.session, now), isFalse);
  });

  test('a running cardio clock is not left open', () {
    final stores = standing();

    age(
      stores,
      startedBefore: const Duration(hours: 2),
      cardio: CardioClock(
        exerciseId: stores.session.current!.exercises.last.id,
        elapsed: Duration.zero,
        runningSince: stores.now().subtract(const Duration(hours: 2)),
      ),
    );

    expect(abandonedWithSets(stores.session, stores.now()), isNull);
  });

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

  testWidgets('names the day and time of the last set', (tester) async {
    final stores = standing();
    age(
      stores,
      startedBefore: const Duration(hours: 24),
      loggedBefore: const Duration(hours: 20, minutes: 55),
    );
    await pumpZ(tester, const SizedBox(key: _start), stores: stores);

    unawaited(
      askAboutAbandoned(
        tester.element(find.byKey(_start)),
        stores.session.current!,
        stores.now(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Push day is still open'), findsOneWidget);
    expect(find.text('5 of 13 sets logged'), findsOneWidget);
    expect(find.text('Last set yesterday at 21:05'), findsOneWidget);
    expect(find.text('Finish at 21:05'), findsOneWidget);
    await expectAccessibleTargets(tester);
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
