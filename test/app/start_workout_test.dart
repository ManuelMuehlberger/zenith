import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zenith/app/start_workout.dart';
import 'package:zenith/dev/sample_stores.dart';
import 'package:zenith/domain/history.dart';
import 'package:zenith/domain/plan.dart';
import 'package:zenith/features/running/running_workout_page.dart';

import '../helpers/redesign_checks.dart';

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
  expect(find.byType(RunningWorkoutPage), findsOneWidget);
}

void main() {
  testWidgets('starts a plan and opens it', (tester) async {
    final stores = SampleStores();
    final plan = stores.plans.plans.first;

    await _startWith(tester, stores, plan: plan);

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

  testWidgets('opens the running workout without starting another', (
    tester,
  ) async {
    final stores = SampleStores(variant: SampleVariant.running);
    final running = stores.session.current!.id;

    await _startWith(tester, stores, plan: stores.plans.plans.last);

    expect(stores.session.current!.id, running);
  });
}
