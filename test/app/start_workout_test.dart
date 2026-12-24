import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/start_workout.dart';
import 'package:zenith/dev/sample_session_store.dart';
import 'package:zenith/dev/sample_session_store.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/history.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/features/running/running_workout_page.dart';

import '../helpers/redesign_checks.dart';
import 'running_shell_harness.dart';

const _start = Key('start');

Future<void> _startWith(
  WidgetTester tester,
  SampleStores stores, {
  WorkoutPlan? plan,
  PastWorkout? repeat,
}) async {
  await pumpZ(tester, const SizedBox(key: _start), stores: stores);
  unawaited(
    startWorkout(
      tester.element(find.byKey(_start)),
      plan: plan,
      repeat: repeat,
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

final Finder _page = find.byType(RunningWorkoutPage);

void main() {
  testWidgets('starts a plan and opens it', (tester) async {
    final stores = SampleStores();
    final plan = stores.plans.plans.first;

    await _startWith(tester, stores, plan: plan);

    expect(_page, findsOneWidget);
    expect(stores.session.current!.planId, plan.id);
  });

  testWidgets('repeats a past workout', (tester) async {
    final stores = SampleStores();
    final past = stores.history.workouts.first;

    await _startWith(tester, stores, repeat: past);

    expect(stores.session.current!.name, past.name);
  });

  testWidgets('starts an empty workout', (tester) async {
    final stores = SampleStores();

    await _startWith(tester, stores);

    expect(stores.session.current!.exercises, isEmpty);
  });

  testWidgets('continues the open workout', (tester) async {
    final stores = standing();
    final open = stores.session.current!.id;

    await _startWith(tester, stores, plan: stores.plans.plans.last);
    expect(find.text('Push day is still open'), findsOneWidget);
    await _tap(tester, 'Continue Push day');

    expect(_page, findsOneWidget);
    expect(stores.session.current!.id, open);
  });

  testWidgets('starting the running workout continues it', (tester) async {
    final stores = standing();
    final open = stores.session.current!;
    final plan = stores.plans.plans.firstWhere((p) => p.id == open.planId);

    await _startWith(tester, stores, plan: plan);

    expect(find.text('Push day is still open'), findsNothing);
    expect(_page, findsOneWidget);
    expect(stores.session.current!.id, open.id);
  });

  testWidgets('finishes the open workout and starts the new one', (
    tester,
  ) async {
    final stores = standing();
    final saved = stores.history.workouts.length;
    final plan = stores.plans.plans.last;

    await _startWith(tester, stores, plan: plan);
    await _tap(tester, 'Finish and start new');

    expect(_page, findsOneWidget);
    expect(stores.history.workouts, hasLength(saved + 1));
    expect(stores.session.current!.planId, plan.id);
  });

  testWidgets('discards the open workout after asking once more', (
    tester,
  ) async {
    final stores = standing();
    final saved = stores.history.workouts.length;
    final plan = stores.plans.plans.last;

    await _startWith(tester, stores, plan: plan);
    await _tap(tester, 'Discard and start new');
    expect(find.text('Discard 5 logged sets?'), findsOneWidget);
    await _tap(tester, 'Discard workout');

    expect(_page, findsOneWidget);
    expect(stores.history.workouts, hasLength(saved));
    expect(stores.session.current!.planId, plan.id);
  });

  testWidgets('keeping going changes nothing', (tester) async {
    final stores = standing();
    final open = stores.session.current!.id;

    await _startWith(tester, stores);
    await _tap(tester, 'Discard and start new');
    await _tap(tester, 'Keep going');

    expect(_page, findsNothing);
    expect(stores.session.current!.id, open);
  });

  testWidgets('closing the sheet changes nothing', (tester) async {
    final stores = standing();
    final open = stores.session.current!.id;

    await _startWith(tester, stores);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    expect(_page, findsNothing);
    expect(stores.session.current!.id, open);
  });

  testWidgets('without a logged set there is nothing to finish', (
    tester,
  ) async {
    final stores = standing();
    age(stores, startedBefore: const Duration(minutes: 5));

    await _startWith(tester, stores, plan: stores.plans.plans.last);
    expect(find.text('Finish and start new'), findsNothing);
    await _tap(tester, 'Discard and start new');

    expect(stores.session.current!.planId, stores.plans.plans.last.id);
  });

  testWidgets('a set from the live card counts before the question', (
    tester,
  ) async {
    final stores = standing();
    final session = stores.session as SampleSessionStore;
    final withSets = session.current;
    age(stores, startedBefore: const Duration(minutes: 5));
    session.whenCatchingUp = () => session.data.running = withSets;

    await _startWith(tester, stores, plan: stores.plans.plans.last);

    expect(find.text('Finish and start new'), findsOneWidget);
  });

  testWidgets('a second tap does not start twice', (tester) async {
    final stores = SampleStores();
    await pumpZ(tester, const SizedBox(key: _start), stores: stores);
    final context = tester.element(find.byKey(_start));

    final first = startWorkout(context);
    final second = startWorkout(context);
    await tester.pumpAndSettle();

    await first;
    await second;
    expect(_page, findsOneWidget);
  });
}
